package daoc.editor.xml;

import java.util.ArrayList;
import java.util.List;

/**
 * Minimal XML tree that remembers where every element sits in the source text.
 * The DOM drops that information, and without it a file cannot be changed in
 * place. Input has already been accepted by a real parser, so this scanner only
 * has to find the boundaries, not to validate.
 */
final class XmlTree {
    static final String COMMENT = "#comment";

    final String name;
    /** Offsets into the source: [start, end) is the whole element, tags included. */
    final int start;
    int end;
    /** [contentStart, contentEnd) is what lies between the tags. */
    int contentStart;
    int contentEnd;
    boolean selfClosing;
    XmlTree parent;
    final List<XmlTree> children = new ArrayList<XmlTree>();
    /** Raw text of a leaf, or the unescaped text of a comment. */
    String text = "";
    private String key;

    private XmlTree(String name, int start) {
        this.name = name;
        this.start = start;
    }

    boolean isComment() {
        return this.name.equals(COMMENT);
    }

    /** True if the element holds other elements rather than a plain value.
     *  The root always does, even if only comments are left in it. */
    boolean isContainer() {
        if (this.parent == null && !this.isComment()) {
            return true;
        }
        for (XmlTree c : this.children) {
            if (!c.isComment()) {
                return true;
            }
        }
        return false;
    }

    /**
     * True for list entries (controls, templates, comments), whose order among
     * each other matters; false for plain properties, whose order does not.
     */
    boolean isItem() {
        if (this.isComment() || this.parent == null || this.parent.parent == null) {
            return true;
        }
        String n = this.name.toLowerCase();
        return this.isContainer() && (n.endsWith("def") || n.endsWith("template"));
    }

    /** Two trees with equal keys have the same content; layout is ignored. */
    String key() {
        if (this.key == null) {
            StringBuilder b = new StringBuilder("<").append(this.name.toLowerCase()).append('>');
            if (this.isContainer()) {
                for (XmlTree c : this.children) {
                    b.append(c.key());
                }
            } else {
                b.append(this.text);
            }
            this.key = b.append("</>").toString();
        }
        return this.key;
    }

    static XmlTree parse(String s) {
        XmlTree root = null;
        XmlTree cur = null;
        int pos = 0;
        while (true) {
            int lt = s.indexOf('<', pos);
            if (lt < 0) {
                break;
            }
            if (s.startsWith("<!--", lt)) {
                pos = after(s, "-->", lt + 4);
                XmlTree c = new XmlTree(COMMENT, lt);
                c.end = pos;
                c.contentStart = lt + 4;
                c.contentEnd = pos - 3;
                c.text = commentText(s.substring(c.contentStart, c.contentEnd));
                // The editor's own "edited with" lines are not content.
                if (cur != null && !c.text.trim().startsWith("@@ ")) {
                    c.parent = cur;
                    cur.children.add(c);
                }
            } else if (s.startsWith("<![CDATA[", lt)) {
                pos = after(s, "]]>", lt);
            } else if (s.startsWith("<?", lt)) {
                pos = after(s, "?>", lt);
            } else if (s.startsWith("<!", lt)) {
                throw new IllegalArgumentException("DOCTYPE is not supported");
            } else if (s.startsWith("</", lt)) {
                pos = after(s, ">", lt);
                String n = s.substring(lt + 2, pos - 1).trim();
                if (cur == null || !cur.name.equals(n)) {
                    throw new IllegalArgumentException("unexpected </" + n + ">");
                }
                cur.contentEnd = lt;
                cur.end = pos;
                if (!cur.isContainer()) {
                    String t = s.substring(cur.contentStart, lt);
                    cur.text = t.trim().isEmpty() && t.indexOf('\n') >= 0 ? "" : t;
                }
                cur = cur.parent;
            } else {
                int close = tagEnd(s, lt);
                int n = lt + 1;
                while (n < close && !Character.isWhitespace(s.charAt(n)) && s.charAt(n) != '/') {
                    n++;
                }
                XmlTree e = new XmlTree(s.substring(lt + 1, n), lt);
                pos = close + 1;
                e.contentStart = e.contentEnd = e.end = pos;
                e.selfClosing = s.charAt(close - 1) == '/';
                e.parent = cur;
                if (cur != null) {
                    cur.children.add(e);
                } else if (root == null) {
                    root = e;
                } else {
                    throw new IllegalArgumentException("more than one root element");
                }
                if (!e.selfClosing) {
                    cur = e;
                }
            }
        }
        if (root == null || cur != null) {
            throw new IllegalArgumentException("incomplete document");
        }
        return root;
    }

    private static int after(String s, String token, int from) {
        int i = s.indexOf(token, from);
        if (i < 0) {
            throw new IllegalArgumentException("missing " + token);
        }
        return i + token.length();
    }

    private static int tagEnd(String s, int from) {
        char quote = 0;
        for (int i = from; i < s.length(); i++) {
            char c = s.charAt(i);
            if (quote != 0) {
                if (c == quote) {
                    quote = 0;
                }
            } else if (c == '"' || c == '\'') {
                quote = c;
            } else if (c == '>') {
                return i;
            }
        }
        throw new IllegalArgumentException("unterminated tag");
    }

    /**
     * The editor escapes comments although XML does not do that, so "a > b"
     * would grow to "&amp;gt;" and so on with every save. Undone here. Also
     * splits "--", which is not allowed inside a comment.
     */
    private static String commentText(String raw) {
        String t = raw.replace("\r\n", "\n").replace("&lt;", "<").replace("&gt;", ">")
                .replace("&quot;", "\"").replace("&amp;", "&");
        while (t.contains("--")) {
            t = t.replace("--", "- -");
        }
        return t.endsWith("-") ? t + " " : t;
    }
}
