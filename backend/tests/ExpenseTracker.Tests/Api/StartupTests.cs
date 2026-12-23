using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;

namespace ExpenseTracker.Tests.Api;

public sealed class StartupTests
{
    [Fact]
    public void Production_refuses_to_start_with_missing_secrets_or_the_log_sms_provider()
    {
        using var factory = new WebApplicationFactory<Program>().WithWebHostBuilder(b =>
        {
            b.UseEnvironment("Production");
            b.UseSetting("Sms:Provider", "Log");
            b.UseSetting("Otp:ExposeCodeInResponse", "true");
        });

        var message = Assert.ThrowsAny<Exception>(() => factory.CreateClient()).ToString();
        Assert.Contains("Jwt:SigningKey", message);
        Assert.Contains("Otp:HashKey", message);
        Assert.Contains("Otp:ExposeCodeInResponse", message);
        Assert.Contains("Sms:Provider", message);
    }
}
