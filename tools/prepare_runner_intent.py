#!/usr/bin/env python3
"""Patch pinned love-android's receiver to materialize shared .love URIs locally."""
from pathlib import Path
import argparse


OLD = '''        if (Objects.equals(mainIntent.getAction(), Intent.ACTION_SEND)) {
            // Convert to simpler intent that our GameActivity can process.
            Uri uri = mainIntent.getParcelableExtra(Intent.EXTRA_STREAM);
            intent.setData(uri);
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        }

        startActivity(intent);
        finish();
    }
}'''

NEW = '''        if (Objects.equals(mainIntent.getAction(), Intent.ACTION_SEND)) {
            Uri uri = mainIntent.getParcelableExtra(Intent.EXTRA_STREAM);
            try {
                File localGame = copyGameToCache(uri);
                // GameActivity passes file:// paths to LÖVE's boot loader. Passing
                // the original content:// URI makes boot.lua treat it as a path.
                intent.setData(Uri.fromFile(localGame));
            } catch (IOException error) {
                Log.e("PluseRunner", "Could not receive the game archive", error);
                Toast.makeText(this, "Không đọc được project từ Pluse Studio", Toast.LENGTH_LONG).show();
                finish();
                return;
            }
        }

        startActivity(intent);
        finish();
    }

    private File copyGameToCache(Uri uri) throws IOException {
        if (uri == null) throw new IOException("Missing shared game archive URI");
        File directory = new File(getCacheDir(), "received_games");
        if (!directory.isDirectory() && !directory.mkdirs()) {
            throw new IOException("Could not create game cache directory");
        }
        long expiry = System.currentTimeMillis() - 24L * 60L * 60L * 1000L;
        File[] oldFiles = directory.listFiles();
        if (oldFiles != null) {
            for (File oldFile : oldFiles) {
                if (oldFile.lastModified() < expiry) oldFile.delete();
            }
        }

        File archive = File.createTempFile("pluse-run-", ".love", directory);
        try (InputStream input = getContentResolver().openInputStream(uri);
             OutputStream output = new FileOutputStream(archive)) {
            if (input == null) throw new IOException("Could not open shared game archive");
            byte[] buffer = new byte[32 * 1024];
            long total = 0;
            int count;
            while ((count = input.read(buffer)) != -1) {
                total += count;
                if (total > 24L * 1024L * 1024L) {
                    throw new IOException("Game archive exceeds 24 MiB");
                }
                output.write(buffer, 0, count);
            }
        } catch (IOException error) {
            archive.delete();
            throw error;
        }
        return archive;
    }
}'''

IMPORTS = '''import android.util.Log;
import android.widget.Toast;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
'''


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--love-android", type=Path, required=True)
    args = parser.parse_args()
    source = args.love_android / "app/src/main/java/org/love2d/android/IntentReceiverActivity.java"
    text = source.read_text(encoding="utf-8")
    if "copyGameToCache(uri)" in text:
        print(f"Runner intent receiver already patched: {source}")
        return
    if OLD not in text:
        raise SystemExit(f"Pinned love-android receiver changed; refusing an unsafe patch: {source}")
    anchor = "import android.os.Bundle;\n"
    if anchor not in text:
        raise SystemExit(f"Could not locate Android import anchor: {source}")
    text = text.replace(anchor, anchor + "\n" + IMPORTS, 1).replace(OLD, NEW, 1)
    source.write_text(text, encoding="utf-8")
    print(f"Patched Runner receiver to copy content URIs into its private cache: {source}")


if __name__ == "__main__":
    main()
