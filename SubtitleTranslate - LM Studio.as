/*
	Real time subtitle translate for PotPlayer using ChatGPT API
*/

// void OnInitialize()
// void OnFinalize()
// string GetTitle() 														-> get title for UI
// string GetVersion														-> get version for manage
// string GetDesc()															-> get detail information
// string GetLoginTitle()													-> get title for login dialog
// string GetLoginDesc()													-> get desc for login dialog
// string GetUserText()														-> get user text for login dialog
// string GetPasswordText()													-> get password text for login dialog
// string ServerLogin(string User, string Pass)								-> login
// string ServerLogout()													-> logout
//------------------------------------------------------------------------------------------------
// array<string> GetSrcLangs() 												-> get source language
// array<string> GetDstLangs() 												-> get target language
// string Translate(string Text, string &in SrcLang, string &in DstLang) 	-> do translate !!

array<string> LangTable = 
{
	"",
	"Albanian",
	"Arabic",
	"Armenian",
	"Awadhi",
	"Azerbaijani",
	"Bashkir",
	"Basque",
	"Belarusian",
	"Bengali",
	"Bhojpuri",
	"Bosnian",
	"Brazilian Portuguese",
	"Bulgarian",
	"Cantonese",
	"Catalan",
	"Chhattisgarhi",
	"Chinese",
	"Croatian",
	"Czech",
	"Danish",
	"Dogri",
	"Dutch",
	"English",
	"Estonian",
	"Faroese",
	"Finnish",
	"French",
	"Galician",
	"Georgian",
	"German",
	"Greek",
	"Gujarati",
	"Haryanvi",
	"Hebrew",
	"Hindi",
	"Hungarian",
	"Indonesian",
	"Irish",
	"Italian",
	"Japanese",
	"Javanese",
	"Kannada",
	"Kashmiri",
	"Kazakh",
	"Konkani",
	"Korean",
	"Kyrgyz",
	"Latvian",
	"Lithuanian",
	"Macedonian",
	"Maithili",
	"Malay",
	"Maltese",
	"Mandarin",
	"Mandarin Chinese",
	"Marathi",
	"Marwari",
	"Min Nan",
	"Moldovan",
	"Mongolian",
	"Montenegrin",
	"Nepali",
	"Norwegian",
	"Oriya",
	"Pashto",
	"Persian",
	"Polish",
	"Portuguese",
	"Punjabi",
	"Rajasthani",
	"Romanian",
	"Russian",
	"Sanskrit",
	"Santali",
	"Serbian",
	"Sindhi",
	"Sinhala",
	"Slovak",
	"Slovene",
	"Slovenian",
	"Spanish",
	"Swedish",
	"Turkish",
	"Ukrainian",
	"Urdu",
	"Uzbek",
	"Vietnamese",
	"Welsh"
};

string UserAgent = "Mozilla/5.0 (Windows NT 6.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/41.0.2228.0 Safari/537.36";

// User-editable defaults.
// The login dialog can override DefaultBaseUrl, DefaultModel, and ApiKey at runtime.
string DefaultBaseUrl = "http://localhost:1234";
string DefaultModel = "";
string RequestTemperature = "0.2";
string RequestMaxTokens = "4096";
string RequestTopP = "0.9";
string RequestFrequencyPenalty = "0";
string RequestPresencePenalty = "0";
bool EnableRequestTimeout = true;
int RequestTimeoutMs = 30000;
bool DebugMode = false;
bool ProtectSubtitleMarkup = true;
bool EnableQualityRetry = true;
int MaxQualityRetries = 1;
bool EnableSubtitleCache = true;
int MaxCacheItems = 256;

array<string> ProtectionTokens =
{
	"__POT_TAG_A__",
	"__POT_TAG_B__",
	"__POT_TAG_C__",
	"__POT_TAG_D__",
	"__POT_TAG_E__",
	"__POT_TAG_F__",
	"__POT_TAG_G__",
	"__POT_TAG_H__",
	"__POT_TAG_I__",
	"__POT_TAG_J__",
	"__POT_TAG_K__",
	"__POT_TAG_L__",
	"__POT_TAG_M__",
	"__POT_TAG_N__",
	"__POT_TAG_O__",
	"__POT_TAG_P__",
	"__POT_TAG_Q__",
	"__POT_TAG_R__",
	"__POT_TAG_S__",
	"__POT_TAG_T__",
	"__POT_TAG_U__",
	"__POT_TAG_V__",
	"__POT_TAG_W__",
	"__POT_TAG_X__",
	"__POT_TAG_Y__",
	"__POT_TAG_Z__"
};

string GetTitle()
{
	return "{$CP949=LM Studio 번역$}{$CP950=LM Studio 翻譯$}{$CP0=LM Studio translate$}";
}

string GetVersion()
{
	return "2";
}

string GetDesc()
{
	return "https://lmstudio.ai/";
}

string GetLoginTitle()
{
	return "LM Studio server";
}

string GetLoginDesc()
{
	return "Input OpenAI-compatible server URL. Optional password field: model=name;key=api-key";
}

string GetUserText()
{
	return "http url:";
}

string GetPasswordText()
{
	return "options:";
}

string http_url;
string runtime_model;
string api_key;
string last_error;
array<string> CacheKeys;
array<string> CacheValues;

string GetOptionValue(string options, string name)
{
	string key = name + "=";
	int start = options.find(key);
	if (start < 0) return "";

	start += key.length();
	int end = options.find(";", start);
	if (end < 0) end = options.length();

	string value = options.substr(start, end - start);
	value.Trim();
	return value;
}

void ClearCache()
{
	while (CacheKeys.size() > 0) CacheKeys.removeAt(0);
	while (CacheValues.size() > 0) CacheValues.removeAt(0);
}

bool IsControlChar(string ch)
{
	if (ch.length() != 1) return false;
	string nul = "\x00";
	if (nul.length() == 1 && ch == nul) return true;
	string controls = "\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0B\x0C\r\x0E\x0F\x10\x11\x12\x13\x14\x15\x16\x17\x18\x19\x1A\x1B\x1C\x1D\x1E\x1F\x7F";
	return controls.find(ch) >= 0;
}

bool ContainsControlChar(string text)
{
	for (int i = 0, len = text.length(); i < len; i++)
	{
		if (IsControlChar(text.substr(i, 1))) return true;
	}
	return false;
}

bool ContainsControlOrWhitespace(string text)
{
	for (int i = 0, len = text.length(); i < len; i++)
	{
		string ch = text.substr(i, 1);
		if (ch == " " || IsControlChar(ch)) return true;
	}
	return false;
}

string StripControlChars(string text)
{
	string ret = "";
	for (int i = 0, len = text.length(); i < len; i++)
	{
		string ch = text.substr(i, 1);
		if (!IsControlChar(ch)) ret += ch;
	}
	return ret;
}

int DigitValue(string ch)
{
	if (ch.length() != 1) return -1;
	string digits = "0123456789";
	return digits.find(ch);
}

bool IsAsciiAlphaNum(string ch)
{
	if (ch.length() != 1) return false;
	string chars = "abcdefghijklmnopqrstuvwxyz0123456789";
	return chars.find(ch) >= 0;
}

bool IsHexDigit(string ch)
{
	if (ch.length() != 1) return false;
	string chars = "0123456789abcdefABCDEF";
	return chars.find(ch) >= 0;
}

bool TryParseStrictPositiveInt(string text, int &out value)
{
	value = 0;
	int len = text.length();
	if (len == 0 || len > 9) return false;

	int firstDigit = DigitValue(text.substr(0, 1));
	if (firstDigit <= 0) return false;

	int num = firstDigit;
	for (int i = 1; i < len; i++)
	{
		int d = DigitValue(text.substr(i, 1));
		if (d < 0) return false;
		num = num * 10 + d;
	}

	value = num;
	return true;
}

bool TryParseStrictJsonNumber(string text, double &out value)
{
	value = 0.0;
	int len = text.length();
	if (len == 0 || len > 16) return false;

	int pos = 0;
	bool negative = false;
	if (text.substr(0, 1) == "-")
	{
		negative = true;
		pos = 1;
		if (pos >= len) return false;
	}

	int firstDigit = DigitValue(text.substr(pos, 1));
	if (firstDigit < 0) return false;

	double num = 0.0;
	if (firstDigit == 0)
	{
		pos++;
		if (pos < len && text.substr(pos, 1) != ".") return false;
	}
	else
	{
		while (pos < len)
		{
			int d = DigitValue(text.substr(pos, 1));
			if (d < 0) break;
			num = num * 10.0 + d;
			pos++;
		}
	}

	if (pos < len)
	{
		if (text.substr(pos, 1) != ".") return false;
		pos++;
		if (pos >= len) return false;

		double scale = 0.1;
		int fracDigits = 0;
		while (pos < len)
		{
			int d = DigitValue(text.substr(pos, 1));
			if (d < 0) return false;
			num += d * scale;
			scale *= 0.1;
			fracDigits++;
			pos++;
		}
		if (fracDigits == 0) return false;
	}

	if (pos != len) return false;
	value = negative ? -num : num;
	return true;
}

string SanitizeJsonNumber(string raw, string fallback, double minVal, double maxVal)
{
	string s = raw;
	s.Trim();
	if (s.empty()) return fallback;
	if (minVal >= 0.0 && s.substr(0, 1) == "-") return fallback;

	double val = 0.0;
	if (!TryParseStrictJsonNumber(s, val)) return fallback;
	if (val < minVal || val > maxVal) return fallback;
	return s;
}

string SanitizeJsonPositiveInt(string raw, string fallback, int minVal, int maxVal)
{
	string s = raw;
	s.Trim();
	int val = 0;
	if (!TryParseStrictPositiveInt(s, val)) return fallback;
	if (val < minVal || val > maxVal) return fallback;
	return s;
}

int GetEffectiveRequestTimeoutMs()
{
	if (RequestTimeoutMs <= 0) return 30000;
	if (RequestTimeoutMs < 1000) return 1000;
	if (RequestTimeoutMs > 300000) return 300000;
	return RequestTimeoutMs;
}

int GetEffectiveMaxQualityRetries()
{
	if (MaxQualityRetries <= 0) return 0;
	if (MaxQualityRetries > 5) return 5;
	return MaxQualityRetries;
}

int GetEffectiveMaxCacheItems()
{
	if (MaxCacheItems <= 0) return 0;
	if (MaxCacheItems > 4096) return 4096;
	return MaxCacheItems;
}

bool IsValidHostname(string hostLower)
{
	int len = hostLower.length();
	if (len == 0 || len > 253) return false;

	int labelLen = 0;
	string prevChar = "";
	for (int i = 0; i < len; i++)
	{
		string ch = hostLower.substr(i, 1);
		if (ch == ".")
		{
			if (labelLen == 0 || prevChar == "-") return false;
			labelLen = 0;
		}
		else if (IsAsciiAlphaNum(ch) || ch == "-")
		{
			if (labelLen == 0 && ch == "-") return false;
			labelLen++;
			if (labelLen > 63) return false;
		}
		else
		{
			return false;
		}
		prevChar = ch;
	}

	if (labelLen == 0 || prevChar == "-") return false;
	return true;
}

bool IsAllDigitsOrDots(string text)
{
	int len = text.length();
	if (len == 0) return false;
	for (int i = 0; i < len; i++)
	{
		string ch = text.substr(i, 1);
		if (ch != "." && DigitValue(ch) < 0) return false;
	}
	return true;
}

bool IsValidIPv4(string host)
{
	int len = host.length();
	if (len < 7 || len > 15) return false;

	int octets = 0;
	int pos = 0;
	while (pos < len)
	{
		int dotIdx = host.find(".", pos);
		string part = dotIdx < 0 ? host.substr(pos) : host.substr(pos, dotIdx - pos);
		int partLen = part.length();
		if (partLen == 0 || partLen > 3) return false;
		if (partLen > 1 && part.substr(0, 1) == "0") return false;

		int val = 0;
		for (int i = 0; i < partLen; i++)
		{
			int d = DigitValue(part.substr(i, 1));
			if (d < 0) return false;
			val = val * 10 + d;
		}
		if (val > 255) return false;

		octets++;
		if (dotIdx < 0) break;
		pos = dotIdx + 1;
		if (pos >= len) return false;
	}

	return octets == 4;
}

bool CountIPv6Groups(string part, bool allowIPv4Tail, int &out groupCount)
{
	groupCount = 0;
	if (part.empty()) return true;
	int len = part.length();
	if (part.substr(0, 1) == ":" || part.substr(len - 1, 1) == ":") return false;

	int pos = 0;
	while (pos < len)
	{
		int colonIdx = part.find(":", pos);
		string seg = colonIdx < 0 ? part.substr(pos) : part.substr(pos, colonIdx - pos);
		if (seg.empty()) return false;

		if (seg.find(".") >= 0)
		{
			if (colonIdx >= 0 || !allowIPv4Tail || !IsValidIPv4(seg)) return false;
			groupCount += 2;
		}
		else
		{
			int segLen = seg.length();
			if (segLen == 0 || segLen > 4) return false;
			for (int i = 0; i < segLen; i++)
			{
				if (!IsHexDigit(seg.substr(i, 1))) return false;
			}
			groupCount += 1;
		}

		if (colonIdx < 0) break;
		pos = colonIdx + 1;
	}

	return true;
}

bool IsValidIPv6Literal(string innerLower)
{
	int len = innerLower.length();
	if (len < 2 || len > 45) return false;
	if (innerLower.find(":") < 0) return false;
	if (innerLower.find(":::") >= 0) return false;

	int doubleColon = innerLower.find("::");
	if (doubleColon < 0)
	{
		int count = 0;
		return CountIPv6Groups(innerLower, true, count) && count == 8;
	}

	if (innerLower.find("::", doubleColon + 2) >= 0) return false;
	string leftPart = innerLower.substr(0, doubleColon);
	string rightPart = innerLower.substr(doubleColon + 2);
	int leftCount = 0;
	int rightCount = 0;
	if (!CountIPv6Groups(leftPart, false, leftCount)) return false;
	if (!CountIPv6Groups(rightPart, true, rightCount)) return false;
	return (leftCount + rightCount) < 8;
}

string SanitizeApiKey(string raw)
{
	string key = raw;
	key.Trim();
	if (key.empty() || ContainsControlOrWhitespace(key)) return "";
	return key;
}

string SanitizeHeaderValue(string raw)
{
	string value = raw;
	value.Trim();
	if (value.empty() || ContainsControlChar(value)) return "";
	return value;
}

bool IsValidHeaderName(string name)
{
	int len = name.length();
	if (len == 0) return false;
	string allowed = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!#$%&'*+-.^_`|~";
	for (int i = 0; i < len; i++)
	{
		if (allowed.find(name.substr(i, 1)) < 0) return false;
	}
	return true;
}

bool AppendSanitizedHeader(string &inout headers, string name, string value)
{
	if (!IsValidHeaderName(name)) return false;
	string safeValue = SanitizeHeaderValue(value);
	if (safeValue.empty()) return false;
	headers += name + ": " + safeValue + "\r\n";
	return true;
}

string GetEffectiveUserAgent()
{
	string ua = SanitizeHeaderValue(UserAgent);
	if (ua.empty()) return "PotPlayer-LMStudio-Translate/2.0";
	return ua;
}

string SanitizeModelName(string raw)
{
	string model = StripControlChars(raw);
	model.Trim();
	return model;
}

string SanitizeLangName(string raw)
{
	string lang = StripControlChars(raw);
	lang.Trim();
	return lang;
}

bool IsRedactionBoundary(string ch)
{
	return ch == " " || ch == "\t" || ch == "\r" || ch == "\n" || ch == "\"" || ch == "'" || ch == ";" || ch == "," || ch == "&" || ch == "?" || ch == "(" || ch == "[" || ch == "{" || ch == "<" || ch == "=" || ch == ":" || ch == "/" || ch == "\\";
}

bool IsSecretDelimiter(string ch)
{
	return ch == " " || ch == "\t" || ch == "\r" || ch == "\n" || ch == "\"" || ch == "'" || ch == ";" || ch == "," || ch == "&" || ch == "#" || ch == ")" || ch == "]" || ch == "}" || ch == ">" || ch == "\\";
}

bool IsAuthScheme(string tokenLower)
{
	return tokenLower == "bearer" || tokenLower == "basic" || tokenLower == "token" || tokenLower == "apikey" || tokenLower == "digest";
}

string ReplaceAllCaseInsensitive(string text, string needle, string replacement)
{
	if (text.empty() || needle.empty()) return text;

	string needleLower = needle;
	needleLower.MakeLower();
	string lower = text;
	lower.MakeLower();

	string ret = "";
	int pos = 0;
	int needleLen = needleLower.length();

	while (pos < text.length())
	{
		int idx = lower.find(needleLower, pos);
		if (idx < 0)
		{
			ret += text.substr(pos);
			break;
		}

		ret += text.substr(pos, idx - pos);
		ret += replacement;
		pos = idx + needleLen;
	}

	return ret;
}

string RedactTokenWithPrefix(string text, string prefixLower)
{
	if (text.empty() || prefixLower.empty()) return text;

	string mask = "[REDACTED]";
	string lower = text;
	lower.MakeLower();
	int pos = 0;
	int prefixLen = prefixLower.length();

	while (pos < text.length())
	{
		int idx = lower.find(prefixLower, pos);
		if (idx < 0) break;

		if (idx > 0 && !IsRedactionBoundary(text.substr(idx - 1, 1)))
		{
			pos = idx + prefixLen;
			continue;
		}

		int valueEnd = idx + prefixLen;
		while (valueEnd < text.length())
		{
			string ch = text.substr(valueEnd, 1);
			if (IsSecretDelimiter(ch)) break;
			valueEnd++;
		}

		if (valueEnd > idx + prefixLen)
		{
			string tail = valueEnd < text.length() ? text.substr(valueEnd) : "";
			text = text.substr(0, idx) + mask + tail;
			lower = text;
			lower.MakeLower();
			pos = idx + mask.length();
		}
		else
		{
			pos = idx + prefixLen;
		}
	}

	return text;
}

string RedactAfterPrefix(string text, string prefixLower, bool requireBoundary, bool preserveAuthScheme)
{
	if (text.empty() || prefixLower.empty()) return text;

	string mask = "[REDACTED]";
	string lower = text;
	lower.MakeLower();
	int pos = 0;
	int prefixLen = prefixLower.length();

	while (pos < text.length())
	{
		int idx = lower.find(prefixLower, pos);
		if (idx < 0) break;

		if (requireBoundary && idx > 0 && !IsRedactionBoundary(text.substr(idx - 1, 1)))
		{
			pos = idx + prefixLen;
			continue;
		}

		int valueStart = idx + prefixLen;
		while (valueStart < text.length())
		{
			string ch = text.substr(valueStart, 1);
			if (ch == " " || ch == "\t") valueStart++;
			else break;
		}

		if (valueStart < text.length())
		{
			string openQuote = text.substr(valueStart, 1);
			if (openQuote == "\"" || openQuote == "'")
			{
				valueStart++;
				while (valueStart < text.length())
				{
					string ch = text.substr(valueStart, 1);
					if (ch == " " || ch == "\t") valueStart++;
					else break;
				}
			}
		}

		if (preserveAuthScheme)
		{
			int schemeEnd = valueStart;
			while (schemeEnd < text.length())
			{
				string ch = text.substr(schemeEnd, 1);
				if (IsSecretDelimiter(ch)) break;
				schemeEnd++;
			}

			if (schemeEnd > valueStart && schemeEnd < text.length())
			{
				string nextCh = text.substr(schemeEnd, 1);
				if (nextCh == " " || nextCh == "\t")
				{
					string scheme = text.substr(valueStart, schemeEnd - valueStart);
					scheme.MakeLower();
					if (IsAuthScheme(scheme))
					{
						valueStart = schemeEnd;
						while (valueStart < text.length())
						{
							string ch = text.substr(valueStart, 1);
							if (ch == " " || ch == "\t") valueStart++;
							else break;
						}

						if (valueStart < text.length())
						{
							string postSchemeQuote = text.substr(valueStart, 1);
							if (postSchemeQuote == "\"" || postSchemeQuote == "'")
							{
								valueStart++;
								while (valueStart < text.length())
								{
									string ch = text.substr(valueStart, 1);
									if (ch == " " || ch == "\t") valueStart++;
									else break;
								}
							}
						}
					}
				}
			}
		}

		if (valueStart + mask.length() <= text.length() && text.substr(valueStart, mask.length()) == mask)
		{
			pos = valueStart + mask.length();
			continue;
		}

		int valueEnd = valueStart;
		while (valueEnd < text.length())
		{
			string ch = text.substr(valueEnd, 1);
			if (IsSecretDelimiter(ch)) break;
			valueEnd++;
		}

		if (valueEnd > valueStart)
		{
			string tail = valueEnd < text.length() ? text.substr(valueEnd) : "";
			text = text.substr(0, valueStart) + mask + tail;
			lower = text;
			lower.MakeLower();
			pos = valueStart + mask.length();
		}
		else
		{
			pos = valueStart > idx ? valueStart : idx + 1;
		}
	}

	return text;
}

string RedactUrlUserInfo(string text)
{
	string mask = "[REDACTED]";
	int pos = 0;

	while (pos < text.length())
	{
		int schemeSep = text.find("://", pos);
		if (schemeSep < 0) break;

		int authorityStart = schemeSep + 3;
		int authorityEnd = authorityStart;
		while (authorityEnd < text.length())
		{
			string ch = text.substr(authorityEnd, 1);
			if (ch == "/" || ch == "?" || ch == "#" || ch == "\\" || IsSecretDelimiter(ch)) break;
			authorityEnd++;
		}

		string authority = text.substr(authorityStart, authorityEnd - authorityStart);
		int atIdx = -1;
		int searchPos = 0;
		while (searchPos < authority.length())
		{
			int found = authority.find("@", searchPos);
			if (found < 0) break;
			atIdx = found;
			searchPos = found + 1;
		}

		if (atIdx > 0)
		{
			int userInfoEnd = authorityStart + atIdx;
			string userInfo = text.substr(authorityStart, atIdx);
			if (userInfo != mask)
			{
				text = text.substr(0, authorityStart) + mask + text.substr(userInfoEnd);
				pos = authorityStart + mask.length() + 1;
				continue;
			}
		}

		pos = authorityEnd > schemeSep ? authorityEnd : schemeSep + 3;
	}

	return text;
}

string RedactSecrets(string message)
{
	if (message.empty()) return message;

	if (!api_key.empty())
	{
		message.replace(api_key, "[REDACTED]");
		if (api_key.length() >= 8)
		{
			message = ReplaceAllCaseInsensitive(message, api_key, "[REDACTED]");
		}

		string cleanedKey = StripControlChars(api_key);
		cleanedKey.Trim();
		if (!cleanedKey.empty() && cleanedKey != api_key)
		{
			message.replace(cleanedKey, "[REDACTED]");
			if (cleanedKey.length() >= 8)
			{
				message = ReplaceAllCaseInsensitive(message, cleanedKey, "[REDACTED]");
			}
		}
	}

	message = RedactUrlUserInfo(message);
	message = RedactTokenWithPrefix(message, "sk-lm-");
	message = RedactTokenWithPrefix(message, "sk-or-");
	message = RedactTokenWithPrefix(message, "sk-proj-");
	message = RedactAfterPrefix(message, "authorization:", true, true);
	message = RedactAfterPrefix(message, "\"authorization\":", true, true);
	message = RedactAfterPrefix(message, "'authorization':", true, true);
	message = RedactAfterPrefix(message, "proxy-authorization:", true, true);
	message = RedactAfterPrefix(message, "\"proxy-authorization\":", true, true);
	message = RedactAfterPrefix(message, "'proxy-authorization':", true, true);
	message = RedactAfterPrefix(message, "bearer ", true, false);
	message = RedactAfterPrefix(message, "bearer\t", true, false);
	message = RedactAfterPrefix(message, "x-api-key:", true, false);
	message = RedactAfterPrefix(message, "\"x-api-key\":", true, false);
	message = RedactAfterPrefix(message, "'x-api-key':", true, false);
	message = RedactAfterPrefix(message, "api-key:", true, false);
	message = RedactAfterPrefix(message, "\"api-key\":", true, false);
	message = RedactAfterPrefix(message, "'api-key':", true, false);
	message = RedactAfterPrefix(message, "api_key:", true, false);
	message = RedactAfterPrefix(message, "\"api_key\":", true, false);
	message = RedactAfterPrefix(message, "'api_key':", true, false);
	message = RedactAfterPrefix(message, "apikey:", true, false);
	message = RedactAfterPrefix(message, "\"apikey\":", true, false);
	message = RedactAfterPrefix(message, "'apikey':", true, false);
	message = RedactAfterPrefix(message, "x-auth-token:", true, false);
	message = RedactAfterPrefix(message, "\"x-auth-token\":", true, false);
	message = RedactAfterPrefix(message, "'x-auth-token':", true, false);
	message = RedactAfterPrefix(message, "access_token:", true, false);
	message = RedactAfterPrefix(message, "\"access_token\":", true, false);
	message = RedactAfterPrefix(message, "'access_token':", true, false);
	message = RedactAfterPrefix(message, "\"token\":", true, false);
	message = RedactAfterPrefix(message, "'token':", true, false);
	message = RedactAfterPrefix(message, "\"secret\":", true, false);
	message = RedactAfterPrefix(message, "'secret':", true, false);
	message = RedactAfterPrefix(message, "\"password\":", true, false);
	message = RedactAfterPrefix(message, "'password':", true, false);
	message = RedactAfterPrefix(message, "api_key=", true, false);
	message = RedactAfterPrefix(message, "apikey=", true, false);
	message = RedactAfterPrefix(message, "api-key=", true, false);
	message = RedactAfterPrefix(message, "access_token=", true, false);
	message = RedactAfterPrefix(message, "auth_token=", true, false);
	message = RedactAfterPrefix(message, "token=", true, false);
	message = RedactAfterPrefix(message, "key=", true, false);
	message = RedactAfterPrefix(message, "secret=", true, false);
	message = RedactAfterPrefix(message, "password=", true, false);
	message = RedactAfterPrefix(message, "passwd=", true, false);
	return message;
}

string DebugReturn(string message)
{
	if (DebugMode) return "[LM Studio translator] " + RedactSecrets(message);
	return "";
}

string BuildCacheKey(string url, string text, string SrcLang, string DstLang)
{
	return url + "\n" + SanitizeModelName(runtime_model) + "\n" + SrcLang + "\n" + DstLang + "\n" + text;
}

string GetCachedTranslation(string key)
{
	if (!EnableSubtitleCache || GetEffectiveMaxCacheItems() <= 0) return "";

	for (int i = 0, len = CacheKeys.size(); i < len; i++)
	{
		if (CacheKeys[i] == key) return CacheValues[i];
	}

	return "";
}

void PutCachedTranslation(string key, string value)
{
	int maxItems = GetEffectiveMaxCacheItems();
	if (!EnableSubtitleCache || maxItems <= 0 || key.empty() || value.empty()) return;

	for (int i = 0, len = CacheKeys.size(); i < len; i++)
	{
		if (CacheKeys[i] == key)
		{
			CacheValues[i] = value;
			return;
		}
	}

	while (CacheKeys.size() >= maxItems && CacheKeys.size() > 0)
	{
		CacheKeys.removeAt(0);
		CacheValues.removeAt(0);
	}

	CacheKeys.insertLast(key);
	CacheValues.insertLast(value);
}

string ProtectMarkup(string text, array<string> &inout protectedParts)
{
	if (!ProtectSubtitleMarkup) return text;

	string ret = "";
	int pos = 0;

	while (pos < text.length())
	{
		int htmlStart = text.find("<", pos);
		int assStart = text.find("{\\", pos);
		int start = -1;
		string closeMark = "";

		if (htmlStart >= 0 && (assStart < 0 || htmlStart < assStart))
		{
			start = htmlStart;
			closeMark = ">";
		}
		else if (assStart >= 0)
		{
			start = assStart;
			closeMark = "}";
		}

		if (start < 0)
		{
			ret += text.substr(pos);
			break;
		}

		if (protectedParts.size() >= ProtectionTokens.size())
		{
			ret += text.substr(pos);
			break;
		}

		int end = text.find(closeMark, start);
		if (end < 0)
		{
			ret += text.substr(pos);
			break;
		}

		ret += text.substr(pos, start - pos);
		string token = ProtectionTokens[protectedParts.size()];
		protectedParts.insertLast(text.substr(start, end - start + 1));
		ret += token;
		pos = end + 1;
	}

	return ret;
}

string RestoreMarkup(string text, array<string> &in protectedParts)
{
	if (!ProtectSubtitleMarkup) return text;

	for (int i = 0, len = protectedParts.size(); i < len; i++)
	{
		text.replace(ProtectionTokens[i], protectedParts[i]);
	}

	return text;
}

bool MissingProtectedToken(string text, array<string> &in protectedParts)
{
	if (!ProtectSubtitleMarkup) return false;

	for (int i = 0, len = protectedParts.size(); i < len; i++)
	{
		if (text.find(ProtectionTokens[i]) < 0) return true;
	}

	return false;
}

string ServerLogin(string User, string Pass)
{
	http_url = "";
	runtime_model = SanitizeModelName(DefaultModel);
	api_key = "";
	last_error = "";
	ClearCache();

	string normalizedUrl = NormalizeBaseUrl(User);
	if (normalizedUrl.empty())
	{
		last_error = "Server URL is invalid. Use an http:// or https:// URL without credentials, query strings, or fragments.";
		return "fail";
	}

	string options = Pass;
	options.Trim();
	if (!options.empty())
	{
		string model = GetOptionValue(options, "model");
		string key = GetOptionValue(options, "key");
		if (key.empty()) key = GetOptionValue(options, "apiKey");
		if (key.empty()) key = GetOptionValue(options, "api_key");

		string rawKey = "";
		if (model.empty() && key.empty())
		{
			rawKey = options;
		}
		else
		{
			if (!model.empty()) runtime_model = SanitizeModelName(model);
			rawKey = key;
		}

		if (!rawKey.empty())
		{
			string safeKey = SanitizeApiKey(rawKey);
			if (safeKey.empty())
			{
				last_error = "API key is invalid. Re-enter a valid key without spaces or control characters.";
				return "fail";
			}
			api_key = safeKey;
		}
	}

	http_url = normalizedUrl;
	return "200 ok";
}

void ServerLogout()
{
	http_url = "";
	runtime_model = "";
	api_key = "";
	last_error = "";
	ClearCache();
}

void OnFinalize()
{
	ServerLogout();
}

array<string> GetSrcLangs()
{
	array<string> ret = LangTable;
	
	return ret;
}

array<string> GetDstLangs()
{
	array<string> ret = LangTable;
	
	ret.erase(0);
	return ret;
}

string findContent(JsonValue node)
{
	if (node.isObject())
	{
		JsonValue content = node["content"];
	        if (content.isString()) return content.asString();

		array<string> keys = node.getKeys();
		for(int i = 0, len = keys.size(); i < len; i++)
		{
			string ret = findContent(node[keys[i]]);
		
			if (!ret.empty()) return ret;
		}

	}
	else if (node.isArray())
	{
		for (int i = 0; i < node.size(); i++)
		{
			string ret = findContent(node[i]);
		
			if (!ret.empty()) return ret;
        }
	}
	return "";
}

string EscapeJson(string text)
{
	text.replace("\\", "\\\\");
	text.replace("\"", "\\\"");
	string nul = "\x00";
	if (nul.length() == 1) text.replace(nul, "\\u0000");
	text.replace("\x01", "\\u0001");
	text.replace("\x02", "\\u0002");
	text.replace("\x03", "\\u0003");
	text.replace("\x04", "\\u0004");
	text.replace("\x05", "\\u0005");
	text.replace("\x06", "\\u0006");
	text.replace("\x07", "\\u0007");
	text.replace("\x08", "\\b");
	text.replace("\t", "\\t");
	text.replace("\n", "\\n");
	text.replace("\x0B", "\\u000b");
	text.replace("\x0C", "\\f");
	text.replace("\r", "\\r");
	text.replace("\x0E", "\\u000e");
	text.replace("\x0F", "\\u000f");
	text.replace("\x10", "\\u0010");
	text.replace("\x11", "\\u0011");
	text.replace("\x12", "\\u0012");
	text.replace("\x13", "\\u0013");
	text.replace("\x14", "\\u0014");
	text.replace("\x15", "\\u0015");
	text.replace("\x16", "\\u0016");
	text.replace("\x17", "\\u0017");
	text.replace("\x18", "\\u0018");
	text.replace("\x19", "\\u0019");
	text.replace("\x1A", "\\u001a");
	text.replace("\x1B", "\\u001b");
	text.replace("\x1C", "\\u001c");
	text.replace("\x1D", "\\u001d");
	text.replace("\x1E", "\\u001e");
	text.replace("\x1F", "\\u001f");
	return text;
}

string DecodeCommonUrlEscapes(string text)
{
	text.replace("%09", "\t");
	text.replace("%0A", "\n");
	text.replace("%0a", "\n");
	text.replace("%0D", "\r");
	text.replace("%0d", "\r");
	text.replace("%20", " ");
	text.replace("%21", "!");
	text.replace("%22", "\"");
	text.replace("%23", "#");
	text.replace("%24", "$");
	text.replace("%26", "&");
	text.replace("%27", "'");
	text.replace("%28", "(");
	text.replace("%29", ")");
	text.replace("%2A", "*");
	text.replace("%2a", "*");
	text.replace("%2B", "+");
	text.replace("%2b", "+");
	text.replace("%2C", ",");
	text.replace("%2c", ",");
	text.replace("%2D", "-");
	text.replace("%2d", "-");
	text.replace("%2E", ".");
	text.replace("%2e", ".");
	text.replace("%2F", "/");
	text.replace("%2f", "/");
	text.replace("%3A", ":");
	text.replace("%3a", ":");
	text.replace("%3B", ";");
	text.replace("%3b", ";");
	text.replace("%3D", "=");
	text.replace("%3d", "=");
	text.replace("%3F", "?");
	text.replace("%3f", "?");
	text.replace("%40", "@");
	text.replace("%5B", "[");
	text.replace("%5b", "[");
	text.replace("%5C", "\\");
	text.replace("%5c", "\\");
	text.replace("%5D", "]");
	text.replace("%5d", "]");
	text.replace("%7B", "{");
	text.replace("%7b", "{");
	text.replace("%7D", "}");
	text.replace("%7d", "}");
	// Decode literal percent last so double-encoded tokens like %2520 are not decoded twice.
	text.replace("%25", "%");
	return text;
}

string NormalizeBaseUrl(string url)
{
	url.Trim();
	if (url.empty())
	{
		url = DefaultBaseUrl;
		url.Trim();
	}
	if (url.empty() || ContainsControlOrWhitespace(url)) return "";
	if (url.find("\\") >= 0 || url.find("?") >= 0 || url.find("#") >= 0) return "";

	string schemePrefix = "";
	int prefixLen = 0;
	if (url.length() > 8)
	{
		string p8 = url.substr(0, 8);
		p8.MakeLower();
		if (p8 == "https://")
		{
			schemePrefix = "https://";
			prefixLen = 8;
		}
	}
	if (prefixLen == 0 && url.length() > 7)
	{
		string p7 = url.substr(0, 7);
		p7.MakeLower();
		if (p7 == "http://")
		{
			schemePrefix = "http://";
			prefixLen = 7;
		}
	}
	if (prefixLen == 0) return "";

	int slashIdx = url.find("/", prefixLen);
	string authority = slashIdx < 0 ? url.substr(prefixLen) : url.substr(prefixLen, slashIdx - prefixLen);
	string path = slashIdx < 0 ? "" : url.substr(slashIdx);

	if (authority.empty() || authority.find("@") >= 0) return "";

	string normalizedAuthority = "";
	if (authority.substr(0, 1) == "[")
	{
		int closeBracket = authority.find("]", 1);
		if (closeBracket < 0) return "";
		string ipv6Host = authority.substr(1, closeBracket - 1);
		ipv6Host.MakeLower();
		if (!IsValidIPv6Literal(ipv6Host)) return "";

		string rest = authority.substr(closeBracket + 1);
		string portPart = "";
		if (!rest.empty())
		{
			if (rest.substr(0, 1) != ":") return "";
			portPart = rest.substr(1);
			if (portPart.find(":") >= 0) return "";
			int port = 0;
			if (!TryParseStrictPositiveInt(portPart, port) || port < 1 || port > 65535) return "";
		}
		normalizedAuthority = "[" + ipv6Host + "]" + (portPart.empty() ? "" : ":" + portPart);
	}
	else
	{
		if (authority.find("[") >= 0 || authority.find("]") >= 0) return "";
		int colonIdx = authority.find(":");
		string host = colonIdx < 0 ? authority : authority.substr(0, colonIdx);
		string portPart = colonIdx < 0 ? "" : authority.substr(colonIdx + 1);
		if (colonIdx >= 0)
		{
			if (portPart.find(":") >= 0) return "";
			int port = 0;
			if (!TryParseStrictPositiveInt(portPart, port) || port < 1 || port > 65535) return "";
		}

		host.MakeLower();
		if (IsAllDigitsOrDots(host))
		{
			if (!IsValidIPv4(host)) return "";
		}
		else
		{
			if (!IsValidHostname(host)) return "";
		}
		normalizedAuthority = host + (portPart.empty() ? "" : ":" + portPart);
	}

	string pathLower = path;
	pathLower.MakeLower();
	if (pathLower.find("%00") >= 0 || pathLower.find("%0a") >= 0 || pathLower.find("%0d") >= 0) return "";
	if (pathLower.find("%2e") >= 0 || pathLower.find("%2f") >= 0 || pathLower.find("%5c") >= 0 || pathLower.find("%25") >= 0) return "";
	if (path.find("//") >= 0) return "";

	while (path.length() > 1 && path.substr(path.length() - 1, 1) == "/")
	{
		path = path.substr(0, path.length() - 1);
	}

	if (path == "/.." || path.find("/../") >= 0 || (path.length() >= 3 && path.substr(path.length() - 3) == "/..")) return "";
	if (path == "/." || path.find("/./") >= 0 || (path.length() >= 2 && path.substr(path.length() - 2) == "/.")) return "";

	pathLower = path;
	pathLower.MakeLower();
	if (pathLower.length() >= 20 && pathLower.substr(pathLower.length() - 20) == "/v1/chat/completions")
	{
		path = path.substr(0, path.length() - 20);
	}
	else if (pathLower.length() >= 3 && pathLower.substr(pathLower.length() - 3) == "/v1")
	{
		path = path.substr(0, path.length() - 3);
	}

	if (path.empty() || path == "/") return schemePrefix + normalizedAuthority + "/";
	return schemePrefix + normalizedAuthority + path + "/";
}

string BuildSendHeader()
{
	string headers = "";
	if (!AppendSanitizedHeader(headers, "Content-Type", "application/json")) return "";
	if (!AppendSanitizedHeader(headers, "accept", "application/json")) return "";
	if (!api_key.empty())
	{
		string safeKey = SanitizeApiKey(api_key);
		if (safeKey.empty()) return "";
		if (!AppendSanitizedHeader(headers, "Authorization", "Bearer " + safeKey)) return "";
	}
	return headers;
}

string getChoiceContent(JsonValue root)
{
	if (root.isObject())
	{
		JsonValue choices = root["choices"];
		if (choices.isArray() && choices.size() > 0)
		{
			JsonValue choice = choices[0];
			if (choice.isObject())
			{
				JsonValue message = choice["message"];
				if (message.isObject())
				{
					JsonValue content = message["content"];
					if (content.isString()) return content.asString();
				}

				JsonValue text = choice["text"];
				if (text.isString()) return text.asString();

				JsonValue delta = choice["delta"];
				if (delta.isObject())
				{
					JsonValue deltaContent = delta["content"];
					if (deltaContent.isString()) return deltaContent.asString();
				}
			}
		}
	}

	return findContent(root);
}

string getErrorMessage(JsonValue root)
{
	if (root.isObject())
	{
		JsonValue error = root["error"];
		if (error.isObject())
		{
			JsonValue message = error["message"];
			if (message.isString()) return message.asString();
		}
		else if (error.isString())
		{
			return error.asString();
		}
	}
	return "";
}

string BuildSystemPrompt(string langPrompt, bool retryMode)
{
	string prompt = langPrompt + " You are a professional subtitle translation engine. Translate only the visible subtitle text into the requested target language. Preserve the original meaning, tone, register, speaker personality, emotion, cultural nuance, humor, idioms, and scene context. Prefer natural, fluent target-language phrasing over literal word-for-word translation. Follow the grammar, punctuation, spacing, and writing conventions of the target language. Keep names, terms, numbers, symbols, and pre-existing non-source-language words unchanged when they should remain as-is. Preserve existing subtitle markup and control codes exactly, including HTML tags, font tags, bracketed effects, and ASS/SSA override blocks like {\\an8}; do not translate or rewrite tags and control codes. Preserve line breaks as much as possible. Never output URL-encoded tokens such as %20, %0A, %2C, %3F, or %5C; use normal spaces, punctuation, line breaks, and characters instead. Output only the translated subtitle text. Do not add explanations, comments, language labels, Markdown, wrapper quotes, or extra text. Do not censor the translation.";

	if (ProtectSubtitleMarkup)
	{
		prompt += " The source may contain placeholder tokens such as __POT_TAG_A__; copy every placeholder token exactly and do not translate, remove, split, or reorder it.";
	}

	if (retryMode)
	{
		prompt += " Retry with stricter formatting: return only the corrected translated subtitle text, preserve all placeholders exactly, and remove any explanatory prefix, Markdown, wrapper quote, or URL-encoded token.";
	}

	return prompt;
}

string BuildPostBody(string systemPrompt, string userText)
{
	string safeModel = SanitizeModelName(runtime_model);
	string modelStr = safeModel.empty() ? "" : "\"model\": \"" + EscapeJson(safeModel) + "\",";
	string tempStr = SanitizeJsonNumber(RequestTemperature, "0.2", 0.0, 2.0);
	string maxTokensStr = SanitizeJsonPositiveInt(RequestMaxTokens, "4096", 1, 1000000);
	string topPStr = SanitizeJsonNumber(RequestTopP, "0.9", 0.0, 1.0);
	string freqPenaltyStr = SanitizeJsonNumber(RequestFrequencyPenalty, "0", -2.0, 2.0);
	string presPenaltyStr = SanitizeJsonNumber(RequestPresencePenalty, "0", -2.0, 2.0);
	string paramsStr = "\"temperature\": " + tempStr + ",\"max_tokens\": " + maxTokensStr + ",\"top_p\": " + topPStr + ",\"frequency_penalty\": " + freqPenaltyStr + ",\"presence_penalty\": " + presPenaltyStr + ",";
	return "{" + modelStr + paramsStr + "\"messages\": [{ \"role\": \"system\", \"content\": \"" + EscapeJson(systemPrompt) + "\" },{ \"role\": \"user\", \"content\": \"" + EscapeJson(userText) + "\" }]}";
}

string SendTranslationRequest(string url, string SendHeader, string systemPrompt, string userText)
{
	last_error = "";

	string baseUrl = NormalizeBaseUrl(url);
	if (baseUrl.empty())
	{
		last_error = "Server URL is invalid. Use an http:// or https:// URL without credentials, query strings, or fragments.";
		return "";
	}

	if (SendHeader.empty())
	{
		last_error = "API key is invalid. Re-enter a valid key without spaces or control characters.";
		return "";
	}

	string endpoint = baseUrl + "v1/chat/completions";
	string Post = BuildPostBody(systemPrompt, userText);
	uintptr http = HostOpenHTTP(endpoint, GetEffectiveUserAgent(), SendHeader, Post, true);
	if (http == 0)
	{
		last_error = RedactSecrets("HTTP request failed: " + endpoint);
		return "";
	}

	string json = HostGetContentHTTP(http);
	int status = HostGetStatusHTTP(http);
	HostCloseHTTP(http);

	JsonReader Reader;
	JsonValue Root;
	string ret = "";

	if (Reader.parse(json, Root) && Root.isObject())
	{
		string error = getErrorMessage(Root);
		if (!error.empty())
		{
			last_error = RedactSecrets("API error: " + error);
		}
		else if (status > 0 && (status < 200 || status >= 300))
		{
			last_error = "HTTP error status: " + formatInt(status);
		}
		else
		{
			ret = getChoiceContent(Root);
			if (ret.empty()) last_error = "No translation content in response.";
		}
	}
	else if (status > 0 && (status < 200 || status >= 300))
	{
		last_error = "HTTP error status " + formatInt(status) + " (non-JSON response).";
	}
	else
	{
		last_error = "Could not parse JSON response.";
	}

	return ret;
}

string CleanTranslatedText(string ret)
{
	ret.replace("<br/>", "\n");
	ret.replace("<br />", "\n");
	ret.replace("<br  />", "\n");
	ret = DecodeCommonUrlEscapes(ret);
	ret.replace("\r\n", "\n");
	ret.replace("\r", "\n");
	ret.replace("\n\n", "\n");
	ret.replace("\n\n", "\n");
	ret.Trim();

	ret = HostRegExpRemove(ret, "^(Here is|Here's) [a-zA-Z ,]+:");
	return ret;
}

bool ContainsUrlEncodedToken(string text)
{
	if (text.find("%20") >= 0 || text.find("%0A") >= 0 || text.find("%0a") >= 0) return true;
	if (text.find("%0D") >= 0 || text.find("%0d") >= 0 || text.find("%2C") >= 0 || text.find("%2c") >= 0) return true;
	if (text.find("%3F") >= 0 || text.find("%3f") >= 0 || text.find("%5C") >= 0 || text.find("%5c") >= 0) return true;
	return false;
}

bool HasInstructionalWrapper(string text)
{
	string probe = text;
	probe.Trim();
	string lower = probe;
	lower.MakeLower();

	if (lower.find("here is") == 0 || lower.find("here's") == 0) return true;
	if (lower.find("translation:") == 0 || lower.find("translated text:") == 0) return true;
	if (lower.find("translated subtitle:") == 0 || lower.find("output:") == 0) return true;
	if (probe.find("```") >= 0) return true;
	return false;
}

bool NeedsQualityRetry(string raw, string cleaned, array<string> &in protectedParts)
{
	if (!EnableQualityRetry || GetEffectiveMaxQualityRetries() <= 0) return false;
	if (raw.empty() || cleaned.empty()) return false;

	if (ContainsUrlEncodedToken(raw)) return true;
	if (HasInstructionalWrapper(raw)) return true;
	if (MissingProtectedToken(raw, protectedParts)) return true;

	return false;
}

string Translate(string Text, string &in SrcLang, string &in DstLang)
{
	if (DebugMode) HostOpenConsole();

	string url = NormalizeBaseUrl(http_url);
	if (url.empty())
	{
		return DebugReturn("Server URL is invalid. Use an http:// or https:// URL without credentials, query strings, or fragments.");
	}

	string SendHeader = BuildSendHeader();
	if (SendHeader.empty())
	{
		return DebugReturn("API key is invalid. Re-enter a valid key without spaces or control characters.");
	}

	if (EnableRequestTimeout) HostIncTimeOut(GetEffectiveRequestTimeoutMs());

	string safeSrcLang = SanitizeLangName(SrcLang);
	string safeDstLang = SanitizeLangName(DstLang);

	string cacheKey = BuildCacheKey(url, Text, safeSrcLang, safeDstLang);
	string cached = GetCachedTranslation(cacheKey);
	if (!cached.empty())
	{
		SrcLang = "UTF8";
		DstLang = "UTF8";
		return cached;
	}

	array<string> protectedParts;
	string requestText = ProtectMarkup(Text, protectedParts);
	string langPrompt = (safeSrcLang.empty() ? "Translate the subtitle" : "Translate from " + safeSrcLang) + " to " + safeDstLang + ".";
	string raw = SendTranslationRequest(url, SendHeader, BuildSystemPrompt(langPrompt, false), requestText);
	string ret = raw.empty() ? "" : CleanTranslatedText(raw);

	if (NeedsQualityRetry(raw, ret, protectedParts))
	{
		int maxRetries = GetEffectiveMaxQualityRetries();
		for (int i = 0; i < maxRetries; i++)
		{
			string retryRaw = SendTranslationRequest(url, SendHeader, BuildSystemPrompt(langPrompt, true), requestText);
			string retryRet = retryRaw.empty() ? "" : CleanTranslatedText(retryRaw);

			if (!retryRet.empty())
			{
				raw = retryRaw;
				ret = retryRet;
				if (!NeedsQualityRetry(raw, ret, protectedParts)) break;
			}
		}
	}

	if (ret.empty()) ret = DebugReturn(last_error);
	else
	{
		ret = RestoreMarkup(ret, protectedParts);
		SrcLang = "UTF8";
		DstLang = "UTF8";
		PutCachedTranslation(cacheKey, ret);
	}
	
	return ret;
}
