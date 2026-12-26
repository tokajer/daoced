/*
 * Replaces the class of the same name in daoced.jar. Based on the decompiled
 * original by Brad Townsend (https://www.bradtownsend.com/daoced/) and subject
 * to his terms. Changed: files are no longer rewritten from scratch on saving,
 * see save().
 */
package daoc.editor.model.nodes;

import daoc.editor.Log;
import daoc.editor.Main;
import daoc.editor.Messages;
import daoc.editor.UIParser;
import daoc.editor.model.UIModel;
import daoc.editor.xml.XmlMerger;
import daoc.editor.xml.XmlText;
import java.io.File;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.StringWriter;
import java.io.Writer;
import java.nio.file.Files;
import java.util.Arrays;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.CharacterData;
import org.w3c.dom.Comment;
import org.w3c.dom.Element;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;
import org.xml.sax.SAXException;

public class IncludeNode
extends ElementNode {
    private boolean defaultFile;
    private boolean loading;
    private String filename;
    private boolean save;
    /*
     * No initialisers for these: the super constructor already calls
     * loadChildren(), and initialisers would run after it.
     */
    /** The file as it was loaded or last saved; null for a new file. */
    private byte[] source;
    private String loadedFrom;
    /** What the editor would write for "source", i.e. the state without changes. */
    private String baseline;

    public IncludeNode() {
        super("Include");
    }

    public IncludeNode(String file) {
        super("Include");
        this.filename = file;
        this.loading = false;
        this.defaultFile = false;
        this.save = true;
    }

    public IncludeNode(Element e) {
        super(e);
    }

    @Override
    public String getName() {
        if (this.defaultFile) {
            return String.valueOf(this.filename) + Messages.getString("IncludeNode.Default");
        }
        return this.filename;
    }

    public void setSave(boolean val) {
        this.save = val;
    }

    public boolean getSave() {
        return this.save;
    }

    public boolean isCustom() {
        return this.filename.startsWith("custom") && this.filename.indexOf("_window.xml") != -1;
    }

    @Override
    public void init() {
    }

    public String getFilename() {
        return this.filename;
    }

    private String getFilename(Element e) {
        String fname = null;
        NodeList kids = e.getChildNodes();
        Node n = kids.item(0);
        if (n != null || n instanceof CharacterData) {
            CharacterData data = (CharacterData)n;
            fname = data.getData();
        }
        return fname;
    }

    @Override
    public void loadChildren(Element e) {
        block10: {
            this.loading = true;
            if (this.filename == null && e != null) {
                this.filename = this.getFilename(e);
                this.save = true;
            }
            if (this.filename != null) {
                UIParser parser = new UIParser(UIModel.getSettings().getGameDir(), Main.getCustomDir());
                try {
                    super.loadChildren(parser.parseCustom(this.filename));
                    this.source = Files.readAllBytes(new File(Main.getCustomDir() + this.filename).toPath());
                    this.loadedFrom = new File(Main.getCustomDir() + this.filename).getAbsolutePath();
                }
                catch (Exception ex) {
                    if (ex instanceof SAXException) {
                        Log.addError(String.valueOf(Messages.getString("IncludeNode.ParsingErrorInFile")) + this.filename + "\"", ex);
                    }
                    if (UIModel.fallback()) {
                        try {
                            this.defaultFile = true;
                            super.loadChildren(parser.parseRoot("/atlantis/" + this.filename));
                            this.source = Files.readAllBytes(new File(
                                    UIModel.getSettings().getGameDir() + "/atlantis/" + this.filename).toPath());
                        }
                        catch (Exception exp) {
                            if (ex instanceof SAXException) {
                                Log.addError(String.valueOf(Messages.getString("IncludeNode.ParsingErrorInFile")) + this.filename + "\"", ex);
                            }
                            Log.addWarning(String.valueOf(Messages.getString("IncludeNode.UnableToLocateIncludeFile")) + this.filename + "\"");
                        }
                        break block10;
                    }
                    this.defaultFile = true;
                }
            } else {
                this.defaultFile = true;
            }
        }
        this.loading = false;
    }

    public void delete() {
        File f = new File(String.valueOf(Main.getCustomDir()) + this.filename);
        if (f.exists() && f.canWrite()) {
            f.delete();
        }
    }

    public boolean isDefault() {
        return this.defaultFile;
    }

    /**
     * Writes only what the user changed into the existing text of the file. A
     * file without changes is not touched.
     */
    public void save() {
        if (!this.save || this.defaultFile || this.filename == null) {
            return;
        }
        File f = new File(Main.getCustomDir() + this.filename);
        try {
            String current = this.serialize();
            byte[] result = this.source == null
                    ? XmlText.bytes(XmlText.toRaw(current, current))
                    : this.mergeInto(this.source, current);
            byte[] onDisk = f.exists() ? Files.readAllBytes(f.toPath()) : null;
            boolean changed = !Arrays.equals(result, this.source);
            if (onDisk != null && (Arrays.equals(onDisk, result)
                    || !changed && this.isInLoadedProject(f))) {
                // Nothing to do. If the file was edited elsewhere in the
                // meantime but not here, the version on disk stays.
                this.remember(result, current);
                return;
            }
            // Never write something that cannot be loaded again.
            parse(result);
            if (onDisk != null && !Arrays.equals(onDisk, this.source)) {
                File bak = backupFile(f);
                Files.write(bak.toPath(), onDisk);
                Log.addWarning("\"" + f + "\" was changed outside the editor. Previous version: " + bak);
            }
            f.getAbsoluteFile().getParentFile().mkdirs();
            Log.addInfo(Messages.getString("IncludeNode.Saving") + f.getAbsolutePath());
            Files.write(f.toPath(), result);
            this.loadedFrom = f.getAbsolutePath();
            this.remember(result, current);
        }
        catch (Exception e) {
            Log.addError(Messages.getString("IncludeNode.UnableToSave") + this.filename, e);
        }
    }

    private void remember(byte[] bytes, String serialized) {
        this.source = bytes;
        this.baseline = serialized;
    }

    private boolean isInLoadedProject(File f) {
        return f.getAbsolutePath().equals(this.loadedFrom);
    }

    private byte[] mergeInto(byte[] original, String current) throws Exception {
        if (this.baseline == null) {
            this.baseline = serialize(original);
        }
        if (XmlMerger.sameContent(this.baseline, current)) {
            return original;
        }
        String raw = XmlText.raw(original);
        String unit = UIModel.getSettings().getSaveTabsNotSpaces() ? "\t" : "    ";
        byte[] rewritten = XmlText.bytes(XmlText.toRaw(current, current));
        try {
            byte[] merged = XmlText.bytes(XmlMerger.merge(raw,
                    XmlText.toRaw(this.baseline, raw), XmlText.toRaw(current, raw), unit));
            // Read the result back: it has to be exactly what is on screen, or
            // at least what a complete rewrite would have led to. Not every
            // state can be stored: an alignment with nothing ticked is left
            // out and comes back as "TopLeft".
            String reloaded = serialize(merged);
            if (XmlMerger.sameContent(reloaded, current)
                    || XmlMerger.sameContent(reloaded, serialize(rewritten))) {
                return merged;
            }
        }
        catch (Exception e) {
            e.printStackTrace();
        }
        // Losing changes would be worse than losing the layout.
        Log.addWarning("Could not keep the formatting of \"" + this.filename + "\", rewriting the file.");
        return rewritten;
    }

    private String serialize() throws IOException {
        StringWriter out = new StringWriter();
        this.writeXMLRoot(out, 0);
        return out.toString();
    }

    /** What the editor would write if it loaded the given file and saved it. */
    private static String serialize(byte[] file) throws Exception {
        IncludeNode holder = new IncludeNode("");
        NodeList kids = parse(file).getChildNodes();
        for (int i = 0; i < kids.getLength(); ++i) {
            Node n = kids.item(i);
            ElementNode child = null;
            if (n instanceof Element && n.getNodeName().equalsIgnoreCase("Include")) {
                // Only the reference, without loading the file behind it.
                child = new IncludeNode(holder.getFilename((Element)n));
            } else if (n instanceof Element) {
                child = UIParser.loadNode((Element)n);
            } else if (n instanceof Comment) {
                child = new CommentNode((Comment)n);
            }
            if (child != null) {
                holder.add(child);
                child.init();
            }
        }
        return holder.serialize();
    }

    /** Same parser settings as in UIParser. */
    private static Element parse(byte[] file) throws Exception {
        DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
        factory.setIgnoringElementContentWhitespace(true);
        return factory.newDocumentBuilder().parse(new ByteArrayInputStream(file)).getDocumentElement();
    }

    private static File backupFile(File f) {
        File bak = new File(f.getPath() + ".bak");
        for (int i = 2; bak.exists(); ++i) {
            bak = new File(f.getPath() + ".bak" + i);
        }
        return bak;
    }

    protected void writeXMLRoot(Writer fout, int indent) throws IOException {
        this.writeXMLLine(fout, indent, IncludeNode.getEncodingLine());
        this.writeXMLLine(fout, indent, IncludeNode.getRootLine());
        String userTag = UIModel.getSettings().getTagLine();
        if (userTag != null && userTag.length() > 0) {
            fout.write("\r\n");
            this.writeXMLLine(fout, 0, "<!-- @@ " + userTag + " -->");
        }
        fout.write("\r\n");
        this.writeXMLLine(fout, 0, "<!-- " + Main.TAG_LINE1 + " -->");
        this.writeXMLLine(fout, 0, "<!-- " + Main.TAG_LINE2 + " -->");
        this.writeXMLChildren(fout, indent);
        this.writeXMLLine(fout, indent, IncludeNode.getRootFooter());
    }

    @Override
    public void writeXML(Writer fout, int indent) throws IOException {
        this.writeXMLLine(fout, indent, "<Include>" + this.filename + "</Include>");
    }

    @Override
    public void fireUpdatedEvent(ElementNode node) {
        if (!this.loading) {
            this.defaultFile = false;
            super.fireUpdatedEvent(this);
        }
        super.fireUpdatedEvent(node);
    }

    public static final String getEncodingLine() {
        switch (UIModel.getSettings().getEncoding()) {
            case 0: {
                return "<?xml version=\"1.0\"?>";
            }
        }
        return "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?>";
    }

    public static final String getRootLine() {
        return "<Root_Element ID=\"DAOCUi\">";
    }

    public static final String getRootFooter() {
        return "</Root_Element>";
    }
}

