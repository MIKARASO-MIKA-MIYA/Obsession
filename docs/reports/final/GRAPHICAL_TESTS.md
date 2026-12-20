# Graphical tests

Godot 4.8 Stable, Linux, Xvfb at 1280×720, Compatibility renderer. The artist functional scenario checks the completed painting on the easel, restored movement after using the desktop or easel, and a timed commission that expires and can be retried. The desktop UI test uses actual viewport mouse events. The art redesign test requires a native audio driver.

- [Artist functional run](artist-functional-1280x720.txt)
- [Public privacy graphical run](public-privacy-1280x720.txt)

Use `tests/run_all.sh` for the default suite and `tests/run_all.sh --headless` for the display-free checks. The public privacy scenario now begins a new game and checks that the phone can show historical public evidence before any RPC setup. Live wallet balance, wallet history, and saved live payment phases require an isolated Testnet node and suitable recorded data.
