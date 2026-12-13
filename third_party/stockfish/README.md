# Stockfish (optional local cache)

ChessDex does **not** ship Stockfish inside the app binary on desktop — it’s too large (~75MB per OS).

When you open **Practice** for the first time, the app asks to download the official Stockfish release into Application Support (a one-time install).

Phones (iOS/Android) use the embedded `stockfish` Flutter plugin instead — no separate download.

Developers who want a pre-seeded binary for testing can still run:

```bash
./tool/fetch_stockfish.sh
```

That only fills `third_party/` / runner folders for local experiments; the product path is the in-app install prompt.
