using System.Globalization;
using Backend.Models;
using Microsoft.Data.Sqlite;

namespace Backend.Services;

/// <summary>
/// Provides SQLite persistence for saved password entries.
/// </summary>
public class SavedPasswordRepository
{
    public const int MaxServiceNameLength = 100;
    public const int MaxUsernameLength = 150;
    public const int MaxPasswordLength = 256;
    public const int MaxSearchLength = 100;

    private readonly string _databasePath;
    private readonly string _connectionString;

    public SavedPasswordRepository(string databasePath)
    {
        _databasePath = databasePath;
        _connectionString = new SqliteConnectionStringBuilder
        {
            DataSource = _databasePath,
            Mode = SqliteOpenMode.ReadWriteCreate
        }.ToString();
    }

    /// <summary>
    /// Ensures the database directory, file, and required table exist.
    /// </summary>
    public void InitializeDatabase()
    {
        string? directory = Path.GetDirectoryName(_databasePath);
        if (!string.IsNullOrWhiteSpace(directory))
        {
            Directory.CreateDirectory(directory);
        }

        using var connection = new SqliteConnection(_connectionString);
        connection.Open();

        using var command = connection.CreateCommand();
        command.CommandText = """
            CREATE TABLE IF NOT EXISTS saved_passwords (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                service_name TEXT NOT NULL,
                username TEXT NOT NULL,
                password TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            """;
        command.ExecuteNonQuery();
    }

    /// <summary>
    /// Retrieves saved passwords ordered from most recent to oldest, optionally filtered by service name or username.
    /// </summary>
    public async Task<IReadOnlyList<SavedPasswordResponse>> GetAllAsync(
        string? search = null,
        CancellationToken cancellationToken = default)
    {
        var results = new List<SavedPasswordResponse>();
        string? trimmedSearch = search?.Trim();

        await using var connection = new SqliteConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);

        await using var command = connection.CreateCommand();
        if (string.IsNullOrEmpty(trimmedSearch))
        {
            command.CommandText = """
                SELECT id, service_name, username, password, created_at
                FROM saved_passwords
                ORDER BY id DESC;
                """;
        }
        else
        {
            string pattern = $"%{EscapeLikePattern(trimmedSearch)}%";
            command.CommandText = """
                SELECT id, service_name, username, password, created_at
                FROM saved_passwords
                WHERE LOWER(service_name) LIKE LOWER($pattern) ESCAPE '\'
                   OR LOWER(username) LIKE LOWER($pattern) ESCAPE '\'
                ORDER BY id DESC;
                """;
            command.Parameters.AddWithValue("$pattern", pattern);
        }

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            results.Add(MapRecord(reader));
        }

        return results;
    }

    /// <summary>
    /// Retrieves a single saved password by its identifier.
    /// </summary>
    public async Task<SavedPasswordResponse?> GetByIdAsync(long id, CancellationToken cancellationToken = default)
    {
        await using var connection = new SqliteConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);

        await using var command = connection.CreateCommand();
        command.CommandText = """
            SELECT id, service_name, username, password, created_at
            FROM saved_passwords
            WHERE id = $id;
            """;
        command.Parameters.AddWithValue("$id", id);

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        if (await reader.ReadAsync(cancellationToken))
        {
            return MapRecord(reader);
        }

        return null;
    }

    /// <summary>
    /// Inserts a new saved password entry and returns the stored record.
    /// </summary>
    public async Task<SavedPasswordResponse> CreateAsync(
        string serviceName,
        string username,
        string password,
        CancellationToken cancellationToken = default)
    {
        string createdAt = DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture);

        await using var connection = new SqliteConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);

        await using var command = connection.CreateCommand();
        command.CommandText = """
            INSERT INTO saved_passwords (service_name, username, password, created_at)
            VALUES ($serviceName, $username, $password, $createdAt);
            SELECT last_insert_rowid();
            """;
        command.Parameters.AddWithValue("$serviceName", serviceName);
        command.Parameters.AddWithValue("$username", username);
        command.Parameters.AddWithValue("$password", password);
        command.Parameters.AddWithValue("$createdAt", createdAt);

        object? scalarResult = await command.ExecuteScalarAsync(cancellationToken);
        long id = Convert.ToInt64(scalarResult, CultureInfo.InvariantCulture);

        return new SavedPasswordResponse(id, serviceName, username, password, createdAt);
    }

    /// <summary>
    /// Deletes a saved password entry by its identifier.
    /// </summary>
    public async Task<bool> DeleteAsync(long id, CancellationToken cancellationToken = default)
    {
        await using var connection = new SqliteConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);

        await using var command = connection.CreateCommand();
        command.CommandText = """
            DELETE FROM saved_passwords
            WHERE id = $id;
            """;
        command.Parameters.AddWithValue("$id", id);

        int affectedRows = await command.ExecuteNonQueryAsync(cancellationToken);
        return affectedRows > 0;
    }

    private static string EscapeLikePattern(string value)
    {
        return value
            .Replace(@"\", @"\\", StringComparison.Ordinal)
            .Replace("%", @"\%", StringComparison.Ordinal)
            .Replace("_", @"\_", StringComparison.Ordinal);
    }

    private static SavedPasswordResponse MapRecord(SqliteDataReader reader)
    {
        return new SavedPasswordResponse(
            Id: reader.GetInt64(0),
            ServiceName: reader.GetString(1),
            Username: reader.GetString(2),
            Password: reader.GetString(3),
            CreatedAt: reader.GetString(4)
        );
    }
}
