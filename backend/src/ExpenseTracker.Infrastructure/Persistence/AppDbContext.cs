using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace ExpenseTracker.Infrastructure.Persistence;

/// <summary>
/// Rows that implement <see cref="IUserOwned"/> are private: every query is filtered to
/// the signed-in user, and new rows are stamped with their id. With nobody signed in,
/// such queries return nothing and such inserts throw.
/// </summary>
public class AppDbContext(DbContextOptions<AppDbContext> options, ICurrentUser currentUser) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<OtpChallenge> OtpChallenges => Set<OtpChallenge>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<RawSms> RawSms => Set<RawSms>();
    public DbSet<Transaction> Transactions => Set<Transaction>();
    public DbSet<MerchantCategoryRule> MerchantCategoryRules => Set<MerchantCategoryRule>();
    public DbSet<MerchantAlias> MerchantAliases => Set<MerchantAlias>();

    // EF evaluates this for every query, so it must be a member of the context.
    private Guid? CurrentUserId => currentUser.Id;

    public override int SaveChanges(bool acceptAllChangesOnSuccess)
    {
        StampOwner();
        return base.SaveChanges(acceptAllChangesOnSuccess);
    }

    public override Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken cancellationToken = default)
    {
        StampOwner();
        return base.SaveChangesAsync(acceptAllChangesOnSuccess, cancellationToken);
    }

    private void StampOwner()
    {
        foreach (var entry in ChangeTracker.Entries<IUserOwned>().Where(e => e.State == EntityState.Added))
        {
            entry.Entity.UserId = CurrentUserId
                ?? throw new InvalidOperationException($"Cannot save {entry.Metadata.ClrType.Name}: nobody is signed in.");
        }
    }

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>(e =>
        {
            e.ToTable("Users");
            e.HasKey(x => x.Id);
            e.Property(x => x.PhoneNumber).HasMaxLength(16).IsUnicode(false).IsRequired();
            e.Property(x => x.FullName).HasMaxLength(100);
            e.Property(x => x.Email).HasMaxLength(254);
            e.Property(x => x.Country).HasMaxLength(60);
            e.Property(x => x.PhotoFile).HasMaxLength(50);
            e.HasIndex(x => x.PhoneNumber).IsUnique();
        });

        b.Entity<OtpChallenge>(e =>
        {
            e.ToTable("OtpChallenges");
            e.HasKey(x => x.UserId);
            e.Property(x => x.CodeHash).HasMaxLength(64).IsUnicode(false).IsRequired();
            e.Property(x => x.RowVersion).IsRowVersion();
            e.HasOne(x => x.User).WithOne().HasForeignKey<OtpChallenge>(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        b.Entity<RefreshToken>(e =>
        {
            e.ToTable("RefreshTokens");
            e.HasKey(x => x.Id);
            e.Property(x => x.TokenHash).HasMaxLength(64).IsUnicode(false).IsRequired();
            e.HasIndex(x => x.TokenHash).IsUnique();
            e.HasIndex(x => x.FamilyId);
            e.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        b.Entity<RawSms>(e =>
        {
            e.ToTable("RawSms");
            e.HasKey(x => x.Id);
            e.Property(x => x.DeviceId).HasMaxLength(100).IsRequired();
            e.Property(x => x.Sender).HasMaxLength(64).IsRequired();
            e.Property(x => x.Body).HasMaxLength(2000).IsRequired();
            e.Property(x => x.ContentHash).HasMaxLength(64).IsFixedLength().IsRequired();
            e.Property(x => x.Status).HasConversion<string>().HasMaxLength(30);
            e.HasIndex(x => new { x.UserId, x.ContentHash }).IsUnique();
            e.HasIndex(x => x.ReceivedAt);
            OwnedByUser(e);

            e.HasOne(x => x.Transaction)
                .WithMany(t => t.SourceMessages)
                .HasForeignKey(x => x.TransactionId)
                .OnDelete(DeleteBehavior.SetNull);
        });

        b.Entity<Transaction>(e =>
        {
            e.ToTable("Transactions");
            e.HasKey(x => x.Id);
            e.Property(x => x.Amount).HasPrecision(18, 2);
            e.Property(x => x.AvailableBalance).HasPrecision(18, 2);
            e.Property(x => x.Currency).HasMaxLength(3).IsRequired();
            e.Property(x => x.Type).HasConversion<string>().HasMaxLength(10);
            e.Property(x => x.Channel).HasConversion<string>().HasMaxLength(20);
            e.Property(x => x.CategorySource).HasConversion<string>().HasMaxLength(20);
            e.Property(x => x.Merchant).HasMaxLength(100);
            e.Property(x => x.CounterpartyVpa).HasMaxLength(100);
            e.Property(x => x.Bank).HasMaxLength(50);
            e.Property(x => x.AccountLast4).HasMaxLength(6);
            e.Property(x => x.ReferenceNumber).HasMaxLength(30);
            e.Property(x => x.Category).HasMaxLength(50).IsRequired();
            e.Property(x => x.Note).HasMaxLength(500);

            e.HasIndex(x => new { x.UserId, x.OccurredAt });
            e.HasIndex(x => new { x.UserId, x.Category, x.OccurredAt });
            e.HasIndex(x => new { x.UserId, x.ReferenceNumber });
            OwnedByUser(e);
        });

        b.Entity<MerchantCategoryRule>(e =>
        {
            e.ToTable("MerchantCategoryRules");
            e.HasKey(x => x.Id);
            e.Property(x => x.MatchKey).HasMaxLength(100).IsRequired();
            e.Property(x => x.Category).HasMaxLength(50).IsRequired();
            e.HasIndex(x => new { x.UserId, x.MatchKey }).IsUnique();
            OwnedByUser(e);
        });

        b.Entity<MerchantAlias>(e =>
        {
            e.ToTable("MerchantAliases");
            e.HasKey(x => x.Id);
            e.Property(x => x.VpaKey).HasMaxLength(100).IsRequired();
            e.Property(x => x.Name).HasMaxLength(100).IsRequired();
            e.HasIndex(x => new { x.UserId, x.VpaKey }).IsUnique();
            OwnedByUser(e);
        });
    }

    private void OwnedByUser<T>(EntityTypeBuilder<T> e) where T : class, IUserOwned
    {
        e.HasQueryFilter(x => x.UserId == CurrentUserId);

        // No cascade: SQL Server rejects two delete paths to RawSms (via user and via transaction).
        e.HasOne<User>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
    }
}
