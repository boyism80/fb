using Fb.Model;

namespace Marketplace.Extension;

public static class StringExtension
{
    public static string ToText(this string key, string locale)
    {
        var row = Table.String[key];
        if (row == null)
        {
            return key;
        }

        var localized = locale switch
        {
            "en" => row.En,
            _ => null
        };
        return string.IsNullOrEmpty(localized) ? row.Ko ?? string.Empty : localized;
    }

    public static string ToCSharpFormat(this string format)
    {
        if (string.IsNullOrEmpty(format))
        {
            return format;
        }

        var result = new System.Text.StringBuilder(format.Length);
        var index = 0;
        var i = 0;

        while (i < format.Length)
        {
            if (format[i] == '{' && i + 1 < format.Length && format[i + 1] == '}')
            {
                // Found {} - replace with {index}
                result.Append('{');
                result.Append(index);
                result.Append('}');
                index++;
                i += 2; // Skip both { and }
            }
            else
            {
                result.Append(format[i]);
                i++;
            }
        }

        return result.ToString();
    }
}