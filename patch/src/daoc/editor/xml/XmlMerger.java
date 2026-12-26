package daoc.editor.xml;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;

/**
 * Carries the user's changes over into the original text of a file and leaves
 * everything else in it alone: indentation, blank lines, comments, element
 * order, line endings and elements the editor does not know.
 *
 * Works on three texts: the original, and what the editor would write for the
 * state right after loading ("before") and for the current state ("after").
 * Only the difference between the latter two is applied to the original.
 */
public final class XmlMerger {
    private static final class Edit {
        final int start;
        final int end;
        final String text;

        Edit(int start, int end, String text) {
            this.start = start;
            this.end = end;
            this.text = text;
        }
    }

    private final String src;
    private final String defaultUnit;
    private final String newline;
    private String unit;
    private final List<Edit> edits = new ArrayList<Edit>();
    /** Element in "before" -> the element in the original it was read from. */
    private final Map<XmlTree, XmlTree> origin = new IdentityHashMap<XmlTree, XmlTree>();
    /** Content -> original element, so that moved controls keep their text. */
    private final Map<String, XmlTree> byContent = new HashMap<String, XmlTree>();
    /** Names the original writes on a single line, children included. */
    private final Map<String, Boolean> inline = new HashMap<String, Boolean>();

    private XmlMerger(String src, String defaultUnit) {
        this.src = src;
        this.defaultUnit = defaultUnit;
        this.newline = src.contains("\r\n") || src.indexOf('\n') < 0 ? "\r\n" : "\n";
    }

    /** @param defaultUnit one indentation step, if the original does not show any */
    public static String merge(String original, String before, String after, String defaultUnit) {
        XmlMerger m = new XmlMerger(original, defaultUnit);
        XmlTree o = XmlTree.parse(original);
        XmlTree b = XmlTree.parse(before);
        XmlTree a = XmlTree.parse(after);
        m.unit = m.detectUnit(o);
        m.collectStyle(o);
        m.map(b, o);
        m.diff(b, a, o);
        return m.apply();
    }

    /** True if both texts have the same content, whatever the layout. */
    public static boolean sameContent(String x, String y) {
        return x.equals(y) || XmlTree.parse(x).key().equals(XmlTree.parse(y).key());
    }

    // --- Relating the editor's view to the original -------------------------

    private void map(XmlTree b, XmlTree o) {
        this.origin.put(b, o);
        if (b.isItem() && !this.byContent.containsKey(b.key())) {
            this.byContent.put(b.key(), o);
        }
        boolean[] used = new boolean[o.children.size()];
        for (XmlTree child : b.children) {
            for (int i = 0; i < used.length; i++) {
                XmlTree c = o.children.get(i);
                if (!used[i] && c.name.equalsIgnoreCase(child.name)
                        && (!c.isComment() || c.text.equals(child.text))) {
                    used[i] = true;
                    this.map(child, c);
                    break;
                }
            }
        }
    }

    private void collectStyle(XmlTree o) {
        if (o.isContainer()) {
            String n = o.name.toLowerCase();
            if (!this.inline.containsKey(n)) {
                this.inline.put(n, this.src.substring(o.start, o.end).indexOf('\n') < 0);
            }
            for (XmlTree c : o.children) {
                this.collectStyle(c);
            }
        }
    }

    // --- Finding the differences --------------------------------------------

    private void diff(XmlTree b, XmlTree a, XmlTree o) {
        if (b.key().equals(a.key())) {
            return;
        }
        if (!b.isContainer() && !a.isContainer()) {
            this.replaceValue(o, a);
            return;
        }
        XmlTree[] match = align(b.children, a.children);
        Map<XmlTree, XmlTree> kept = new IdentityHashMap<XmlTree, XmlTree>();
        for (int i = 0; i < match.length; i++) {
            XmlTree child = b.children.get(i);
            XmlTree from = this.origin.get(child);
            if (match[i] == null) {
                if (from != null) {
                    this.edits.add(new Edit(this.gapStart(from), from.end, ""));
                }
            } else if (from != null) {
                kept.put(match[i], from);
                this.diff(child, match[i], from);
            } else if (child.key().equals(match[i].key())) {
                // A default the original does not spell out: leave it that way.
                kept.put(match[i], null);
            }
        }
        this.insertMissing(a, o, kept);
    }

    /** For every element of b its counterpart in a, or null if it was removed. */
    private static XmlTree[] align(List<XmlTree> b, List<XmlTree> a) {
        XmlTree[] match = new XmlTree[b.size()];
        int lo = 0;
        while (lo < b.size() && lo < a.size() && b.get(lo).key().equals(a.get(lo).key())) {
            match[lo] = a.get(lo);
            lo++;
        }
        int hb = b.size();
        int ha = a.size();
        while (hb > lo && ha > lo && b.get(hb - 1).key().equals(a.get(ha - 1).key())) {
            match[--hb] = a.get(--ha);
        }
        // Longest common subsequence of what is left; the gaps in between hold
        // changed, added and removed elements.
        int n = hb - lo;
        int m = ha - lo;
        int[][] len = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                len[i][j] = b.get(lo + i).key().equals(a.get(lo + j).key())
                        ? len[i + 1][j + 1] + 1 : Math.max(len[i + 1][j], len[i][j + 1]);
            }
        }
        int i = 0;
        int j = 0;
        int gi = 0;
        int gj = 0;
        while (i < n && j < m) {
            if (b.get(lo + i).key().equals(a.get(lo + j).key())) {
                pairGap(b, a, lo + gi, lo + i, lo + gj, lo + j, match);
                match[lo + i] = a.get(lo + j);
                gi = ++i;
                gj = ++j;
            } else if (len[i + 1][j] >= len[i][j + 1]) {
                i++;
            } else {
                j++;
            }
        }
        pairGap(b, a, lo + gi, hb, lo + gj, ha, match);
        return match;
    }

    /** Pairs changed elements within a gap: same name, as similar as possible. */
    private static void pairGap(List<XmlTree> b, List<XmlTree> a, int b0, int b1, int a0, int a1,
            XmlTree[] match) {
        int n = b1 - b0;
        int m = a1 - a0;
        if (n == 0 || m == 0) {
            return;
        }
        double[][] cost = new double[n + 1][m + 1];
        double[][] pair = new double[n][m];
        for (int i = n; i >= 0; i--) {
            for (int j = m; j >= 0; j--) {
                if (i == n || j == m) {
                    cost[i][j] = (n - i) + (m - j);
                    continue;
                }
                pair[i][j] = distance(b.get(b0 + i), a.get(a0 + j));
                cost[i][j] = Math.min(pair[i][j] + cost[i + 1][j + 1],
                        1 + Math.min(cost[i + 1][j], cost[i][j + 1]));
            }
        }
        int i = 0;
        int j = 0;
        while (i < n && j < m) {
            if (cost[i][j] == pair[i][j] + cost[i + 1][j + 1]) {
                match[b0 + i++] = a.get(a0 + j++);
            } else if (cost[i][j] == 1 + cost[i + 1][j]) {
                i++;
            } else {
                j++;
            }
        }
    }

    /** 0 = equal, 2 = as bad as removing one and adding the other, more = never. */
    private static double distance(XmlTree x, XmlTree y) {
        if (!x.name.equalsIgnoreCase(y.name)) {
            return 1000;
        }
        if (!x.isItem() || !x.isContainer()) {
            return 0.1;
        }
        Map<String, Integer> count = new HashMap<String, Integer>();
        for (XmlTree c : x.children) {
            Integer k = count.get(c.key());
            count.put(c.key(), k == null ? 1 : k + 1);
        }
        int same = 0;
        for (XmlTree c : y.children) {
            Integer k = count.get(c.key());
            if (k != null && k > 0) {
                same++;
                count.put(c.key(), k - 1);
            }
        }
        return 1.9 * (1 - (double) same / Math.max(1, Math.max(x.children.size(), y.children.size())));
    }

    // --- Turning them into text edits ---------------------------------------

    private void replaceValue(XmlTree o, XmlTree a) {
        String value = a.isComment() ? a.text.replace("\n", this.newline) : value(a);
        if (o.selfClosing) {
            int slash = this.src.lastIndexOf('/', o.end);
            this.edits.add(new Edit(slash, o.end, ">" + value + "</" + o.name + ">"));
            return;
        }
        int end = o.contentEnd;
        if (!o.children.isEmpty()) {
            // <X>5<!-- note --></X>: keep the note.
            end = o.children.get(0).start;
        }
        this.edits.add(new Edit(o.contentStart, end, value));
    }

    private void insertMissing(XmlTree a, XmlTree o, Map<XmlTree, XmlTree> kept) {
        List<XmlTree> all = a.children;
        StringBuilder orphans = new StringBuilder();
        String inner = this.indentOf(o) + this.unit;
        for (int i = 0; i < all.size(); i++) {
            XmlTree node = all.get(i);
            if (kept.containsKey(node)) {
                continue;
            }
            boolean item = node.isItem();
            XmlTree prev = null;
            XmlTree next = null;
            for (int k = i - 1; k >= 0 && prev == null; k--) {
                prev = all.get(k).isItem() == item ? kept.get(all.get(k)) : null;
            }
            for (int k = i + 1; k < all.size() && next == null; k++) {
                next = all.get(k).isItem() == item ? kept.get(all.get(k)) : null;
            }
            if (prev == null && next == null) {
                // No sibling of the same kind: controls go behind the last
                // property, properties in front of the first control.
                for (XmlTree k : all) {
                    XmlTree from = kept.get(k);
                    if (from == null) {
                        continue;
                    }
                    if (item && (prev == null || from.start > prev.start)) {
                        prev = from;
                    } else if (!item && (next == null || from.start < next.start)) {
                        next = from;
                    }
                }
            }
            if (prev != null) {
                int at = item ? prev.end : this.skipLineComment(prev.end);
                this.edits.add(new Edit(at, at, this.gap(prev) + this.render(node, this.indentOf(prev))));
            } else if (next != null) {
                this.edits.add(new Edit(next.start, next.start,
                        this.render(node, this.indentOf(next)) + this.gap(next)));
            } else {
                orphans.append(this.newline).append(inner).append(this.render(node, inner));
            }
        }
        if (orphans.length() == 0) {
            return;
        }
        if (o.selfClosing) {
            int slash = this.src.lastIndexOf('/', o.end);
            this.edits.add(new Edit(slash, o.end, ">" + orphans + this.newline + this.indentOf(o)
                    + "</" + o.name + ">"));
        } else {
            int at = o.contentEnd;
            while (at > o.contentStart && Character.isWhitespace(this.src.charAt(at - 1))) {
                at--;
            }
            String tail = at == o.contentEnd ? this.newline + this.indentOf(o) : "";
            this.edits.add(new Edit(at, at, orphans + tail));
        }
    }

    private String render(XmlTree n, String indent) {
        if (n.isComment()) {
            return "<!--" + n.text.replace("\n", this.newline) + "-->";
        }
        XmlTree old = n.isItem() ? this.byContent.get(n.key()) : null;
        if (old != null) {
            return this.src.substring(old.start, old.end);
        }
        if (!n.isContainer()) {
            return "<" + n.name + ">" + value(n) + "</" + n.name + ">";
        }
        boolean oneLine = Boolean.TRUE.equals(this.inline.get(n.name.toLowerCase()));
        StringBuilder b = new StringBuilder("<").append(n.name).append('>');
        for (XmlTree c : n.children) {
            if (!oneLine) {
                b.append(this.newline).append(indent).append(this.unit);
            }
            b.append(this.render(c, indent + this.unit));
        }
        if (!oneLine) {
            b.append(this.newline).append(indent);
        }
        return b.append("</").append(n.name).append('>').toString();
    }

    /** The editor writes some values unescaped; a bare "&" would break the file. */
    private static String value(XmlTree n) {
        return n.text.replaceAll("&(?!(?:\\w+|#\\d+|#x[0-9a-fA-F]+);)", "&amp;");
    }

    private String apply() {
        // Stable sort: insertions at the same spot keep their order, and come
        // before a removal that starts there.
        Collections.sort(this.edits, new Comparator<Edit>() {
            @Override
            public int compare(Edit x, Edit y) {
                if (x.start != y.start) {
                    return x.start < y.start ? -1 : 1;
                }
                boolean xi = x.start == x.end;
                boolean yi = y.start == y.end;
                return xi == yi ? 0 : xi ? -1 : 1;
            }
        });
        StringBuilder out = new StringBuilder(this.src.length() + 256);
        int pos = 0;
        for (Edit e : this.edits) {
            if (e.start < pos) {
                throw new IllegalStateException("overlapping edits");
            }
            out.append(this.src, pos, e.start).append(e.text);
            pos = e.end;
        }
        return out.append(this.src, pos, this.src.length()).toString();
    }

    // --- Layout of the original ---------------------------------------------

    /** Start of the whitespace in front of an element. */
    private int gapStart(XmlTree o) {
        int i = o.start;
        while (i > 0 && Character.isWhitespace(this.src.charAt(i - 1))) {
            i--;
        }
        return i;
    }

    private String gap(XmlTree o) {
        return this.src.substring(this.gapStart(o), o.start);
    }

    /** Indentation of the line an element starts in. */
    private String indentOf(XmlTree o) {
        int line = this.src.lastIndexOf('\n', o.start - 1) + 1;
        int i = line;
        while (i < o.start && (this.src.charAt(i) == ' ' || this.src.charAt(i) == '\t')) {
            i++;
        }
        return this.src.substring(line, i);
    }

    private String detectUnit(XmlTree o) {
        for (XmlTree c : o.children) {
            for (XmlTree g : c.children) {
                String outer = this.indentOf(c);
                String in = this.indentOf(g);
                if (in.length() > outer.length() && in.startsWith(outer)) {
                    return in.substring(outer.length());
                }
            }
        }
        return this.defaultUnit;
    }

    private int skipLineComment(int from) {
        int i = from;
        while (i < this.src.length() && (this.src.charAt(i) == ' ' || this.src.charAt(i) == '\t')) {
            i++;
        }
        if (!this.src.startsWith("<!--", i)) {
            return from;
        }
        int end = this.src.indexOf("-->", i) + 3;
        return this.src.substring(i, end).indexOf('\n') < 0 ? end : from;
    }
}
