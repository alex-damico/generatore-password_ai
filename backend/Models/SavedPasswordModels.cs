using System.Text.Json.Serialization;

namespace Backend.Models;

/// <summary>
/// Common contract for creating or updating a saved password entry.
/// </summary>
public interface ISavedPasswordRequest
{
    string? ServiceName { get; }
    string? Username { get; }
    string? Password { get; }
    string? Notes { get; }
}

/// <summary>
/// Request payload for saving a password entry.
/// </summary>
public record CreateSavedPasswordRequest(
    [property: JsonPropertyName("serviceName")] string? ServiceName = null,
    [property: JsonPropertyName("username")] string? Username = null,
    [property: JsonPropertyName("password")] string? Password = null,
    [property: JsonPropertyName("notes")] string? Notes = null
) : ISavedPasswordRequest;

/// <summary>
/// Request payload for updating an existing saved password entry.
/// </summary>
public record UpdateSavedPasswordRequest(
    [property: JsonPropertyName("serviceName")] string? ServiceName = null,
    [property: JsonPropertyName("username")] string? Username = null,
    [property: JsonPropertyName("password")] string? Password = null,
    [property: JsonPropertyName("notes")] string? Notes = null
) : ISavedPasswordRequest;

/// <summary>
/// Response payload representing a saved password entry.
/// </summary>
public record SavedPasswordResponse(
    [property: JsonPropertyName("id")] long Id,
    [property: JsonPropertyName("serviceName")] string ServiceName,
    [property: JsonPropertyName("username")] string Username,
    [property: JsonPropertyName("password")] string Password,
    [property: JsonPropertyName("notes")] string? Notes,
    [property: JsonPropertyName("createdAt")] string CreatedAt
);

/// <summary>
/// Standard API error response payload.
/// </summary>
public record ErrorResponse(
    [property: JsonPropertyName("error")] string Error
);
