using System.Text.Json.Serialization;

namespace Backend.Models;

/// <summary>
/// Request payload for saving a password entry.
/// </summary>
public record CreateSavedPasswordRequest(
    [property: JsonPropertyName("serviceName")] string? ServiceName = null,
    [property: JsonPropertyName("username")] string? Username = null,
    [property: JsonPropertyName("password")] string? Password = null
);

/// <summary>
/// Response payload representing a saved password entry.
/// </summary>
public record SavedPasswordResponse(
    [property: JsonPropertyName("id")] long Id,
    [property: JsonPropertyName("serviceName")] string ServiceName,
    [property: JsonPropertyName("username")] string Username,
    [property: JsonPropertyName("password")] string Password,
    [property: JsonPropertyName("createdAt")] string CreatedAt
);

/// <summary>
/// Standard API error response payload.
/// </summary>
public record ErrorResponse(
    [property: JsonPropertyName("error")] string Error
);
