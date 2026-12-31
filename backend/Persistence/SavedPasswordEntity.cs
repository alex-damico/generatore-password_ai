namespace Backend.Persistence;

/// <summary>
/// Represents a saved password record persisted in SQLite via Entity Framework Core.
/// </summary>
public class SavedPasswordEntity
{
    public const int MaxServiceNameLength = 100;
    public const int MaxUsernameLength = 150;
    public const int MaxPasswordLength = 256;
    public const int MaxNotesLength = 500;

    public long Id { get; set; }

    public string ServiceName { get; set; } = string.Empty;

    public string Username { get; set; } = string.Empty;

    public string Password { get; set; } = string.Empty;

    public string? Notes { get; set; }

    public string CreatedAt { get; set; } = string.Empty;
}
