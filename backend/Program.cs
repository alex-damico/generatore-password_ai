using System.Data;
using System.Diagnostics.CodeAnalysis;
using Backend.Models;
using Backend.Persistence;
using Backend.Services;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Scalar.AspNetCore;

var builder = WebApplication.CreateBuilder(args);

// Configure listening on http://localhost:5000
var urls = Environment.GetEnvironmentVariable("ASPNETCORE_URLS") ?? "http://localhost:5000";
builder.WebHost.UseUrls(urls);

// Add OpenAPI services
builder.Services.AddOpenApi();

// Resolve SQLite database path (backend/data/passwords.db) and register EF Core DbContext and repository
string databasePath = ResolveDatabasePath(builder.Configuration, builder.Environment.ContentRootPath);
string? databaseDirectory = Path.GetDirectoryName(databasePath);
if (!string.IsNullOrWhiteSpace(databaseDirectory))
{
    Directory.CreateDirectory(databaseDirectory);
}

string connectionString = new SqliteConnectionStringBuilder
{
    DataSource = databasePath,
    Mode = SqliteOpenMode.ReadWriteCreate
}.ToString();

builder.Services.AddDbContext<PasswordsDbContext>(options =>
    options.UseSqlite(connectionString));
builder.Services.AddScoped<SavedPasswordRepository>();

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

// Ensure SQLite database file, saved_passwords table, and notes column exist on startup
using (var scope = app.Services.CreateScope())
{
    var dbContext = scope.ServiceProvider.GetRequiredService<PasswordsDbContext>();
    dbContext.Database.EnsureCreated();
    EnsureNotesColumnExists(dbContext);
}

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

app.MapGet("/saved-passwords", async (string? search, SavedPasswordRepository repository, CancellationToken cancellationToken) =>
{
    string? trimmedSearch = search?.Trim();
    if (!string.IsNullOrEmpty(trimmedSearch) && trimmedSearch.Length > SavedPasswordRepository.MaxSearchLength)
    {
        return Results.BadRequest(new ErrorResponse(
            $"Search query must not exceed {SavedPasswordRepository.MaxSearchLength} characters."));
    }

    var items = await repository.GetAllAsync(trimmedSearch, cancellationToken);
    return Results.Ok(items);
})
.WithName("GetSavedPasswords")
.WithSummary("List saved passwords ordered from most recent to oldest, with optional search filtering by service name, username, or notes")
.Produces<IReadOnlyList<SavedPasswordResponse>>(StatusCodes.Status200OK)
.Produces<ErrorResponse>(StatusCodes.Status400BadRequest);

app.MapGet("/saved-passwords/{id:long}", async (long id, SavedPasswordRepository repository, CancellationToken cancellationToken) =>
{
    var item = await repository.GetByIdAsync(id, cancellationToken);
    if (item is null)
    {
        return Results.NotFound(new ErrorResponse($"Saved password with id {id} was not found."));
    }

    return Results.Ok(item);
})
.WithName("GetSavedPasswordById")
.WithSummary("Retrieve details of a single saved password by id")
.Produces<SavedPasswordResponse>(StatusCodes.Status200OK)
.Produces<ErrorResponse>(StatusCodes.Status404NotFound);

app.MapPost("/saved-passwords", async (
    CreateSavedPasswordRequest? request,
    SavedPasswordRepository repository,
    CancellationToken cancellationToken) =>
{
    if (!TryValidateSavedPasswordRequest(request, out var validated, out var validationError))
    {
        return Results.BadRequest(validationError);
    }

    var created = await repository.CreateAsync(
        validated.ServiceName,
        validated.Username,
        validated.Password,
        validated.Notes,
        cancellationToken);
    return Results.Created($"/saved-passwords/{created.Id}", created);
})
.WithName("CreateSavedPassword")
.WithSummary("Save a generated password for a service and username")
.Produces<SavedPasswordResponse>(StatusCodes.Status201Created)
.Produces<ErrorResponse>(StatusCodes.Status400BadRequest);

app.MapPut("/saved-passwords/{id:long}", async (
    long id,
    UpdateSavedPasswordRequest? request,
    SavedPasswordRepository repository,
    CancellationToken cancellationToken) =>
{
    if (!TryValidateSavedPasswordRequest(request, out var validated, out var validationError))
    {
        return Results.BadRequest(validationError);
    }

    var updated = await repository.UpdateAsync(
        id,
        validated.ServiceName,
        validated.Username,
        validated.Password,
        validated.Notes,
        cancellationToken);

    if (updated is null)
    {
        return Results.NotFound(new ErrorResponse($"Saved password with id {id} was not found."));
    }

    return Results.Ok(updated);
})
.WithName("UpdateSavedPassword")
.WithSummary("Update an existing saved password by id")
.Produces<SavedPasswordResponse>(StatusCodes.Status200OK)
.Produces<ErrorResponse>(StatusCodes.Status400BadRequest)
.Produces<ErrorResponse>(StatusCodes.Status404NotFound);

app.MapDelete("/saved-passwords/{id:long}", async (long id, SavedPasswordRepository repository, CancellationToken cancellationToken) =>
{
    bool deleted = await repository.DeleteAsync(id, cancellationToken);
    if (!deleted)
    {
        return Results.NotFound(new ErrorResponse($"Saved password with id {id} was not found."));
    }

    return Results.NoContent();
})
.WithName("DeleteSavedPassword")
.WithSummary("Delete a saved password by id")
.Produces(StatusCodes.Status204NoContent)
.Produces<ErrorResponse>(StatusCodes.Status404NotFound);

app.Run();

static bool TryValidateSavedPasswordRequest(
    ISavedPasswordRequest? request,
    [NotNullWhen(true)] out ValidatedSavedPasswordInput? validated,
    [NotNullWhen(false)] out ErrorResponse? error)
{
    validated = null;

    if (request is null)
    {
        error = new ErrorResponse("Request body is required.");
        return false;
    }

    string serviceName = request.ServiceName?.Trim() ?? string.Empty;
    if (string.IsNullOrEmpty(serviceName))
    {
        error = new ErrorResponse("Service name is required.");
        return false;
    }

    if (serviceName.Length > SavedPasswordRepository.MaxServiceNameLength)
    {
        error = new ErrorResponse(
            $"Service name must not exceed {SavedPasswordRepository.MaxServiceNameLength} characters.");
        return false;
    }

    string username = request.Username?.Trim() ?? string.Empty;
    if (string.IsNullOrEmpty(username))
    {
        error = new ErrorResponse("Username is required.");
        return false;
    }

    if (username.Length > SavedPasswordRepository.MaxUsernameLength)
    {
        error = new ErrorResponse(
            $"Username must not exceed {SavedPasswordRepository.MaxUsernameLength} characters.");
        return false;
    }

    string? password = request.Password;
    if (string.IsNullOrWhiteSpace(password))
    {
        error = new ErrorResponse("Password is required.");
        return false;
    }

    if (password.Length > SavedPasswordRepository.MaxPasswordLength)
    {
        error = new ErrorResponse(
            $"Password must not exceed {SavedPasswordRepository.MaxPasswordLength} characters.");
        return false;
    }

    string? trimmedNotes = request.Notes?.Trim();
    string? notes = string.IsNullOrEmpty(trimmedNotes) ? null : trimmedNotes;
    if (notes is not null && notes.Length > SavedPasswordRepository.MaxNotesLength)
    {
        error = new ErrorResponse(
            $"Notes must not exceed {SavedPasswordRepository.MaxNotesLength} characters.");
        return false;
    }

    validated = new ValidatedSavedPasswordInput(serviceName, username, password, notes);
    error = null;
    return true;
}

static void EnsureNotesColumnExists(PasswordsDbContext dbContext)
{
    var connection = dbContext.Database.GetDbConnection();
    bool shouldClose = connection.State != ConnectionState.Open;
    if (shouldClose)
    {
        connection.Open();
    }

    try
    {
        bool hasNotesColumn = false;
        using (var pragmaCommand = connection.CreateCommand())
        {
            pragmaCommand.CommandText = "PRAGMA table_info(saved_passwords);";
            using var reader = pragmaCommand.ExecuteReader();
            int nameOrdinal = reader.GetOrdinal("name");
            while (reader.Read())
            {
                if (!reader.IsDBNull(nameOrdinal) &&
                    string.Equals(reader.GetString(nameOrdinal), "notes", StringComparison.OrdinalIgnoreCase))
                {
                    hasNotesColumn = true;
                    break;
                }
            }
        }

        if (!hasNotesColumn)
        {
            using var alterCommand = connection.CreateCommand();
            alterCommand.CommandText = "ALTER TABLE saved_passwords ADD COLUMN notes TEXT NULL;";
            alterCommand.ExecuteNonQuery();
        }
    }
    finally
    {
        if (shouldClose)
        {
            connection.Close();
        }
    }
}

static string ResolveDatabasePath(IConfiguration configuration, string contentRootPath)
{
    string? configuredPath = configuration["Database:Path"];
    if (string.IsNullOrWhiteSpace(configuredPath))
    {
        configuredPath = configuration["DATABASE_PATH"];
    }

    if (!string.IsNullOrWhiteSpace(configuredPath))
    {
        return Path.GetFullPath(configuredPath);
    }

    if (File.Exists(Path.Combine(contentRootPath, "backend.csproj")))
    {
        return Path.Combine(contentRootPath, "data", "passwords.db");
    }

    string nestedBackendPath = Path.Combine(contentRootPath, "backend");
    if (File.Exists(Path.Combine(nestedBackendPath, "backend.csproj")))
    {
        return Path.Combine(nestedBackendPath, "data", "passwords.db");
    }

    return Path.Combine(contentRootPath, "data", "passwords.db");
}

sealed record ValidatedSavedPasswordInput(string ServiceName, string Username, string Password, string? Notes);
