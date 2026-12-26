package com.midori.xga;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.Enumeration;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/** Finds the obfuscated {@code boolean name()} that returns a GMS flag, by the flag's id. */
public class DexScanner {
    // Length of each instruction in 16-bit code units, indexed by opcode.
    private static final String WIDTHS =
            "1123123123111111111232235223211221223331123332222222222222222211" +
            "1111222222222222222222222222222222222222222222333331333331111111" +
            "1111111111111111222222222222222222222222222222221111111111111111" +
            "1111111111111111222222222222222222211111111111111111111111443322";

    private final ByteBuffer dex;
    private final int stringIds, typeIds, protoIds, methodIds, classDefs;

    private DexScanner(byte[] data) {
        dex = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN);
        stringIds = dex.getInt(60);
        typeIds = dex.getInt(68);
        protoIds = dex.getInt(76);
        methodIds = dex.getInt(92);
        classDefs = dex.getInt(100);
    }

    /** Returns {className, methodName}, or null. */
    public static String[] findFlagGetter(String apkPath, String flagId) throws IOException {
        byte[] id = flagId.getBytes(StandardCharsets.UTF_8);
        try (ZipFile zip = new ZipFile(apkPath)) {
            Enumeration<? extends ZipEntry> entries = zip.entries();
            while (entries.hasMoreElements()) {
                ZipEntry entry = entries.nextElement();
                if (!entry.getName().endsWith(".dex")) continue;
                byte[] data = read(zip, entry);
                if (!contains(data, id)) continue;
                String[] getter = new DexScanner(data).find(flagId);
                if (getter != null) return getter;
            }
        }
        return null;
    }

    private String[] find(String flagId) {
        int flag = -1;
        for (int i = 0, n = dex.getInt(56); i < n && flag < 0; i++) {
            if (flagId.equals(string(i))) flag = i;
        }
        if (flag < 0) return null;

        for (int c = 0, n = dex.getInt(96); c < n; c++) {
            int def = classDefs + c * 32;
            int classData = dex.getInt(def + 24);
            if (classData == 0) continue;
            int[][] methods = methods(classData);
            for (int[] m : methods) {
                if (!uses(m[1], flag, -1)) continue;
                // Newer GMS returns the flag from this method; older GMS wraps it in a getter.
                int getter = isBooleanGetter(m[0]) ? m[0] : callerOf(methods, m[0]);
                if (getter >= 0) {
                    return new String[]{className(dex.getInt(def)), string(dex.getInt(methodIds + getter * 8 + 4))};
                }
            }
        }
        return null;
    }

    private int callerOf(int[][] methods, int target) {
        for (int[] m : methods) {
            if (isBooleanGetter(m[0]) && uses(m[1], -1, target)) return m[0];
        }
        return -1;
    }

    /** Whether the method takes no parameters and returns boolean. */
    private boolean isBooleanGetter(int method) {
        int proto = protoIds + u16(methodIds + method * 8 + 2) * 12;
        return dex.getInt(proto + 8) == 0 && "Z".equals(string(dex.getInt(typeIds + dex.getInt(proto + 4) * 4)));
    }

    /** Whether the code loads the given string or invokes the given method (-1: ignore). */
    private boolean uses(int code, int string, int method) {
        if (code == 0) return false;
        int end = code + 16 + dex.getInt(code + 12) * 2;
        for (int ip = code + 16; ip < end; ip = next(ip)) {
            int op = dex.get(ip) & 0xFF;
            if (op == 0x1A && u16(ip + 2) == string) return true;           // const-string
            if (op == 0x1B && dex.getInt(ip + 2) == string) return true;    // const-string/jumbo
            boolean invoke = (op >= 0x6E && op <= 0x72) || (op >= 0x74 && op <= 0x78);
            if (invoke && u16(ip + 2) == method) return true;
        }
        return false;
    }

    /** Offset of the instruction after the one at ip; switch and array payloads count as one. */
    private int next(int ip) {
        int op = dex.get(ip) & 0xFF;
        int payload = op == 0 ? dex.get(ip + 1) : 0;
        long units;
        if (payload == 1) {
            units = u16(ip + 2) * 2L + 4;
        } else if (payload == 2) {
            units = u16(ip + 2) * 4L + 2;
        } else if (payload == 3) {
            units = ((dex.getInt(ip + 4) & 0xFFFFFFFFL) * u16(ip + 2) + 1) / 2 + 4;
        } else {
            units = WIDTHS.charAt(op) - '0';
        }
        return Math.toIntExact(ip + units * 2);
    }

    /** Returns {method index, code offset} of every method of a class. */
    private int[][] methods(int classData) {
        int[] p = {classData};
        int fields = uleb128(p) + uleb128(p);
        int direct = uleb128(p);
        int[][] methods = new int[direct + uleb128(p)][];
        for (int i = 0; i < fields; i++) {
            uleb128(p);
            uleb128(p);
        }
        int index = 0;
        for (int i = 0; i < methods.length; i++) {
            // Indexes are deltas and restart with the virtual methods.
            if (i == direct) index = 0;
            index += uleb128(p);
            uleb128(p);
            methods[i] = new int[]{index, uleb128(p)};
        }
        return methods;
    }

    private String className(int type) {
        String desc = string(dex.getInt(typeIds + type * 4));
        return desc.substring(1, desc.length() - 1).replace('/', '.');
    }

    private String string(int index) {
        int[] p = {dex.getInt(stringIds + index * 4)};
        uleb128(p);
        int end = p[0];
        while (dex.get(end) != 0) end++;
        return new String(dex.array(), p[0], end - p[0], StandardCharsets.UTF_8);
    }

    private int u16(int off) {
        return dex.getShort(off) & 0xFFFF;
    }

    private int uleb128(int[] p) {
        int value = 0;
        for (int shift = 0; ; shift += 7) {
            byte b = dex.get(p[0]++);
            value |= (b & 0x7F) << shift;
            if (b >= 0) return value;
        }
    }

    private static byte[] read(ZipFile zip, ZipEntry entry) throws IOException {
        try (InputStream in = zip.getInputStream(entry); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buf = new byte[65536];
            for (int n; (n = in.read(buf)) != -1; ) out.write(buf, 0, n);
            return out.toByteArray();
        }
    }

    private static boolean contains(byte[] data, byte[] target) {
        outer:
        for (int i = 0; i <= data.length - target.length; i++) {
            for (int j = 0; j < target.length; j++) {
                if (data[i + j] != target[j]) continue outer;
            }
            return true;
        }
        return false;
    }
}
