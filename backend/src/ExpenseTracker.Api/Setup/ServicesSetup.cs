using ExpenseTracker.Core.Abstractions;
using ExpenseTracker.Core.Categorization;
using ExpenseTracker.Core.Parsing;
using ExpenseTracker.Core.Services;
using ExpenseTracker.Infrastructure.Auth;
using ExpenseTracker.Infrastructure.Persistence;
using ExpenseTracker.Infrastructure.Services;
using ExpenseTracker.Infrastructure.Sms;
using ExpenseTracker.Infrastructure.Users;
using Microsoft.EntityFrameworkCore;

namespace ExpenseTracker.Api.Setup;

public static class ServicesSetup
{
    public static IServiceCollection AddExpenseServices(this IServiceCollection services, IConfiguration config)
    {
        // Retry on dropped connections: Azure SQL serverless takes a few seconds to wake from auto-pause.
        services.AddDbContext<AppDbContext>(o => o.UseSqlServer(config.GetConnectionString("Default"),
            sql => sql.EnableRetryOnFailure(maxRetryCount: 6, maxRetryDelay: TimeSpan.FromSeconds(10), errorNumbersToAdd: null)));
        services.AddOptions<ReportingOptions>().BindConfiguration(ReportingOptions.Section);

        services.AddSingleton<ITransactionSmsParser, RegexTransactionSmsParser>();
        services.AddSingleton<ITransactionCategorizer, RuleBasedCategorizer>();
        services.AddScoped<IMerchantMemoryStore, MerchantMemoryStore>();
        services.AddScoped<IDuplicateTransactionFinder, DuplicateTransactionFinder>();
        services.AddScoped<ISmsIngestionService, SmsIngestionService>();
        services.AddScoped<ITransactionService, TransactionService>();
        services.AddScoped<IDashboardService, DashboardService>();
        return services;
    }

    /// <summary>OTP sign-in, sessions and profile. Unsafe settings stop the app from starting.</summary>
    public static IServiceCollection AddUserServices(this IServiceCollection services, IHostEnvironment env)
    {
        services.AddOptions<OtpOptions>().BindConfiguration(OtpOptions.Section).ValidateDataAnnotations()
            .Validate(o => env.IsDevelopment() || !o.ExposeCodeInResponse,
                "Otp:ExposeCodeInResponse is on outside Development: anyone could sign in as anyone.")
            .ValidateOnStart();
        services.AddOptions<LoginSessionOptions>().BindConfiguration(LoginSessionOptions.Section).ValidateDataAnnotations().ValidateOnStart();
        services.AddOptions<PhotoStorageOptions>().BindConfiguration(PhotoStorageOptions.Section).ValidateDataAnnotations().ValidateOnStart();

        services.AddSingleton(TimeProvider.System);
        services.AddScoped<IOtpService, OtpService>();
        services.AddScoped<ISessionService, SessionService>();
        services.AddScoped<IAuthService, AuthService>();
        services.AddScoped<IProfileService, ProfileService>();
        services.AddSingleton<IPhotoStorage, LocalPhotoStorage>();

        // To add a real provider: implement ISmsSender, accept its name here, and register it by that name.
        services.AddOptions<SmsOptions>().BindConfiguration(SmsOptions.Section)
            .Validate(o => o.Provider == SmsOptions.LogProvider && env.IsDevelopment(),
                "Sms:Provider must name a real SMS provider outside Development. None is implemented yet; \"Log\" works in Development only.")
            .ValidateOnStart();
        services.AddSingleton<ISmsSender, LogOnlySmsSender>();
        return services;
    }
}
