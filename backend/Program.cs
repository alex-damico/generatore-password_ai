using Backend.Models;
using Backend.Services;
using Scalar.AspNetCore;

var builder = WebApplication.CreateBuilder(args);

// Configure listening on http://localhost:5000
var urls = Environment.GetEnvironmentVariable("ASPNETCORE_URLS") ?? "http://localhost:5000";
builder.WebHost.UseUrls(urls);

// Add OpenAPI services
builder.Services.AddOpenApi();

// Enable CORS to allow requests from the frontend
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyHeader()
              .AllowAnyMethod();
    });
});

var app = builder.Build();

app.UseCors();

// Map OpenAPI document and Scalar API reference UI
app.MapOpenApi();
app.MapScalarApiReference();

// Optional redirect from root to Scalar UI for quick browser access
app.MapGet("/", () => Results.Redirect("/scalar/v1"));

app.MapPost("/genera-password", (GeneratePasswordRequest? request) =>
{
    string mode = string.IsNullOrWhiteSpace(request?.Mode)
        ? "password"
        : request.Mode.Trim().ToLowerInvariant();

    if (mode == "password")
    {
        int length = request?.Length is > 0 ? request.Length.Value : PasswordGeneratorService.DefaultLength;
        if (length > PasswordGeneratorService.MaxLength)
        {
            return Results.BadRequest(new
            {
                error = $"Length must not exceed {PasswordGeneratorService.MaxLength}."
            });
        }

        bool includeNumbers = request?.Number ?? true;
        bool includeSymbols = request?.Symbol ?? true;

        string password = PasswordGeneratorService.GeneratePassword(length, includeNumbers, includeSymbols);
        return Results.Ok(new GeneratePasswordResponse(password));
    }

    if (mode == "passphrase")
    {
        int wordCount = request?.WordCount ?? PassphraseGeneratorService.DefaultWordCount;
        if (wordCount < PassphraseGeneratorService.MinWordCount || wordCount > PassphraseGeneratorService.MaxWordCount)
        {
            return Results.BadRequest(new
            {
                error = $"Word count must be between {PassphraseGeneratorService.MinWordCount} and {PassphraseGeneratorService.MaxWordCount}."
            });
        }

        string separator = request?.Separator ?? PassphraseGeneratorService.DefaultSeparator;
        if (separator.Length > PassphraseGeneratorService.MaxSeparatorLength)
        {
            return Results.BadRequest(new
            {
                error = $"Separator must be at most {PassphraseGeneratorService.MaxSeparatorLength} characters long."
            });
        }

        bool capitalize = request?.Capitalize ?? false;
        bool includeNumber = request?.Number ?? false;

        string passphrase = PassphraseGeneratorService.GeneratePassphrase(
            wordCount,
            separator,
            capitalize,
            includeNumber);

        return Results.Ok(new GeneratePasswordResponse(passphrase));
    }

    return Results.BadRequest(new
    {
        error = "Invalid mode. Supported values are 'password' and 'passphrase'."
    });
})
.WithName("GeneratePassword")
.WithSummary("Generate a cryptographically secure random password or Italian passphrase")
.Produces<GeneratePasswordResponse>(StatusCodes.Status200OK)
.Produces(StatusCodes.Status400BadRequest);

app.Run();
