package daoc.editor.xml;

import java.nio.charset.Charset;
import java.nio.charset.CharsetEncoder;
import java.nio.charset.StandardCharsets;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Encoding of the XML files. The original editor always wrote with the platform
 * encoding, whatever the XML declaration said, which garbled umlauts.
 *
 * Existing files are handled as "raw" strings with one char per byte. That way
 * every byte that is not changed survives, even in files whose content does not
 * match their declared encoding.
 */
public final class XmlText {
    private static final Pattern DECLARED =
            Pattern.compile("^(?:\u00EF\u00BB\u00BF)?<\\?xml[^>]*encoding\\s*=\\s*[\"']([^\"']+)[\"']");

    private XmlText() {
    }

    public static String raw(byte[] bytes) {
        return new String(bytes, StandardCharsets.ISO_8859_1);
    }

    public static byte[] bytes(String raw) {
        return raw.getBytes(StandardCharsets.ISO_8859_1);
    }

    /** Text as raw string in the encoding that the given document declares. */
    public static String toRaw(String text, String document) {
        Matcher m = DECLARED.matcher(document);
        Charset cs = m.find() ? Charset.forName(m.group(1)) : StandardCharsets.UTF_8;
        CharsetEncoder enc = cs.newEncoder();
        StringBuilder b = new StringBuilder(text.length());
        for (int i = 0; i < text.length(); ) {
            int cp = text.codePointAt(i);
            String c = new String(Character.toChars(cp));
            if (cp < 128) {
                b.append(c);
            } else if (enc.canEncode(c)) {
                b.append(raw(c.getBytes(cs)));
            } else {
                b.append("&#").append(cp).append(';');
            }
            i += c.length();
        }
        return b.toString();
    }
}
