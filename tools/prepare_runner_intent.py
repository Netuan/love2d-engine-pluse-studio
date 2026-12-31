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

# LÖVE 12 tries the Vulkan backend first on Android 10+ (see pinned
# src/modules/graphics/Graphics.cpp: rendererOrder = VULKAN, OPENGL). Vulkan
# additive blending / MSAA / high-DPI can corrupt colors on some Android GPUs
# (observed as a cyan star rendered in solid green). Passing
# --excluderenderers vulkan after the game path makes boot.lua/arg.lua choose
# the OpenGL ES backend, which love-android has always used on Android.
GAME_ARGS_OLD = "                args = new String[]{{{value}}};"
GAME_ARGS_NEW = '                args = new String[]{{{value}, "--excluderenderers", "vulkan"}};'


def patch_receiver(source: Path) -> bool:
    text = source.read_text(encoding="utf-8")
    if "copyGameToCache(uri)" in text:
        print(f"Runner intent receiver already patched: {source}")
        return False
    if OLD not in text:
        raise SystemExit(f"Pinned love-android receiver changed; refusing an unsafe patch: {source}")
    anchor = "import android.os.Bundle;\n"
    if anchor not in text:
        raise SystemExit(f"Could not locate Android import anchor: {source}")
    text = text.replace(anchor, anchor + "\n" + IMPORTS, 1).replace(OLD, NEW, 1)
    source.write_text(text, encoding="utf-8")
    print(f"Patched Runner receiver to copy content URIs into its private cache: {source}")
    return True


def patch_renderer(source: Path) -> bool:
    text = source.read_text(encoding="utf-8")
    if '"--excluderenderers", "vulkan"' in text:
        print(f"Runner renderer override already patched: {source}")
        return False
    changed = False
    for value in ("game.toString()", "path"):
        old = GAME_ARGS_OLD.format(value=value)
        new = GAME_ARGS_NEW.format(value=value)
        if old in text:
            text = text.replace(old, new, 1)
            changed = True
    if not changed:
        raise SystemExit(f"Pinned love-android GameActivity args changed; refusing an unsafe patch: {source}")
    source.write_text(text, encoding="utf-8")
    print(f"Patched Runner to force OpenGL ES backend (exclude Vulkan): {source}")
    return True


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--love-android", type=Path, required=True)
    args = parser.parse_args()
    patch_receiver(args.love_android / "app/src/main/java/org/love2d/android/IntentReceiverActivity.java")
    patch_renderer(args.love_android / "app/src/main/java/org/love2d/android/GameActivity.java")


if __name__ == "__main__":
    main()
