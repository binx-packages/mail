# Contributing to mail

Thanks for helping! mail is BinX's package for sending email.

## Reporting a problem or an idea

Questions and open-ended ideas go to the [discussions board](https://github.com/orgs/binx-lang/discussions), shared by every BinX repository. For a bug or a concrete change, use the issue forms: they ask for what's needed to act on it (the smallest example, `binx --version`, your setup). Search the issues first; it may already be there. A security problem goes to GitHub's private [Report a vulnerability](https://github.com/binx-packages/mail/security/advisories/new) form, never a public issue.

## Pull requests

Every change comes with a test, and `./test.sh` passes (it starts Mailpit three ways and PostgreSQL in Docker, and runs the tests against them with 100% coverage required). Format with `binx fmt`, and say what changed in the README.

A change to what goes on the wire (MIME, SMTP, an API's request) needs a test checking the exact text sent, as the tests beside it do. Never put a real key, password or address in a test: the keys and certificates in `tests/data/` are made for the tests (`tests/data/make-certs.sh`).

For anything bigger than a fix, open an issue first. One pull request per change.

Everything else (how to behave, what makes a good change) is in the [BinX contributing guide](https://github.com/binx-lang/compiler/blob/main/CONTRIBUTING.md).

## License of contributions

This repository is licensed under the [Apache License, Version 2.0](LICENSE). By sending a pull request, you agree that your contribution is licensed the same way (section 5 of the license), including its patent grant. Only send code you wrote yourself, or code whose license allows it.
