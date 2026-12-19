# Contributing

Start with [AGENTS.md](AGENTS.md) for the build and test commands. A small failing kernel, its compiler ID, the command used and the expected result are the most useful way to report a translation bug. Share only code and archives you have permission to distribute.

Keep new MIR lowering rules narrow. Include a regression test under `tests/mir`, document any target assumptions and regenerate the example when the emitter changes. Explain which proof obligations and which C tests ran. See [the audit](docs/AUDIT.md) for known gaps.
