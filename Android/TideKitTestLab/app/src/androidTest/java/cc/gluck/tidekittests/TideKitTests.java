package cc.gluck.tidekittests;

import static org.junit.Assert.assertEquals;

import android.content.Context;
import android.content.res.AssetManager;
import android.util.Log;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.util.Map;
import org.junit.Test;
import org.junit.runner.RunWith;

/** Runs TideKit's Swift tests (swift-testing) on the device and fails if any of them fail. */
@RunWith(AndroidJUnit4.class)
public class TideKitTests {
    private static final String TAG = "TideKitTests";

    @Test
    public void swiftTestsPass() throws Exception {
        Context test = InstrumentationRegistry.getInstrumentation().getContext();
        Context app = InstrumentationRegistry.getInstrumentation().getTargetContext();
        File dir = new File(app.getFilesDir(), "tk");
        deleteTree(dir);
        copyAssets(test.getAssets(), "tk", dir);
        File runner = new File(dir, "TideKitTests-test-runner");
        if (!runner.setExecutable(true, false)) throw new IOException("chmod failed");

        ProcessBuilder pb = new ProcessBuilder(runner.getAbsolutePath(), "--testing-library", "swift-testing");
        pb.directory(dir);
        pb.redirectErrorStream(true);
        Map<String, String> env = pb.environment();
        env.put("LD_LIBRARY_PATH", dir.getAbsolutePath());
        env.put("NO_COLOR", "1");
        env.put("HOME", app.getFilesDir().getAbsolutePath());
        env.put("TMPDIR", app.getCacheDir().getAbsolutePath());
        Process p = pb.start();

        StringBuilder failures = new StringBuilder();
        String summary = "";
        try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()))) {
            String line;
            while ((line = r.readLine()) != null) {
                Log.i(TAG, line);
                if (line.contains("✘") || line.contains("failed") || line.contains("Fatal error")) failures.append(line).append('\n');
                if (line.contains("Test run with")) summary = line;
            }
        }
        int code = p.waitFor();
        Log.i(TAG, "exit code " + code + ": " + summary);
        assertEquals("TideKit Swift tests failed. " + summary + "\n" + failures, 0, code);
    }

    private static void copyAssets(AssetManager am, String path, File dest) throws IOException {
        String[] children = am.list(path);
        if (children != null && children.length > 0) {
            if (!dest.mkdirs() && !dest.isDirectory()) throw new IOException("mkdir " + dest);
            for (String c : children) copyAssets(am, path + "/" + c, new File(dest, c));
            return;
        }
        try (InputStream in = am.open(path); OutputStream out = new FileOutputStream(dest)) {
            byte[] buf = new byte[1 << 16];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
        }
    }

    private static void deleteTree(File f) {
        File[] kids = f.listFiles();
        if (kids != null) for (File k : kids) deleteTree(k);
        f.delete();
    }
}
