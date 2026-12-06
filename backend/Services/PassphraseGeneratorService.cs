using System.Security.Cryptography;

namespace Backend.Services;

/// <summary>
/// Provides cryptographically secure passphrase generation using an Italian word list.
/// </summary>
public static class PassphraseGeneratorService
{
    public const int DefaultWordCount = 4;
    public const int MinWordCount = 2;
    public const int MaxWordCount = 20;
    public const string DefaultSeparator = "-";
    public const int MaxSeparatorLength = 3;

    public static string GeneratePassphrase(
        int wordCount,
        string separator,
        bool capitalize,
        bool includeNumber)
    {
        if (wordCount < MinWordCount || wordCount > MaxWordCount)
        {
            throw new ArgumentOutOfRangeException(
                nameof(wordCount),
                $"Word count must be between {MinWordCount} and {MaxWordCount}.");
        }

        string[] words = ItalianWordList.Words;
        var selectedWords = new string[wordCount];
        var usedIndices = new HashSet<int>();

        for (int i = 0; i < wordCount; i++)
        {
            int index = SelectUniqueIndex(words.Length, usedIndices);
            string word = words[index];

            if (capitalize && word.Length > 0)
            {
                word = char.ToUpperInvariant(word[0]) + word[1..];
            }

            selectedWords[i] = word;
        }

        if (includeNumber)
        {
            int targetWordIndex = RandomNumberGenerator.GetInt32(wordCount);
            int randomNumber = RandomNumberGenerator.GetInt32(0, 100);
            selectedWords[targetWordIndex] += randomNumber.ToString();
        }

        return string.Join(separator, selectedWords);
    }

    private static int SelectUniqueIndex(int poolSize, HashSet<int> usedIndices)
    {
        // Avoid duplicate words within the same passphrase when the word list is large enough
        if (usedIndices.Count < poolSize)
        {
            int candidate;
            do
            {
                candidate = RandomNumberGenerator.GetInt32(poolSize);
            }
            while (!usedIndices.Add(candidate));

            return candidate;
        }

        return RandomNumberGenerator.GetInt32(poolSize);
    }
}
