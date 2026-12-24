# Security

myelin ships a lock screen with its own PAM service (`shell/pam/myelin`), an idle lock, and a Bluetooth
pairing agent. A flaw in any of them can let someone into your session, so please report it privately.

## Report

Use GitHub's private reporting: **Security → Report a vulnerability** on this repository
(<https://github.com/gnalab/myelin/security/advisories/new>). Please do not open an issue.

Say what you did, what happened, your compositor and its version, and how you installed myelin.
A fix goes into a release as soon as it is ready, and you are credited in its notes unless you ask
not to be.

## In scope

- Getting past the lock screen, or seeing or using what it covers, without the password
- The lock not engaging when it should: on idle, before sleep, on logind's lock request, from
  `myelin ipc call lock lock`
- The PAM service doing more or less than authenticating the user
- A Bluetooth pairing accepted without the user's answer

## Supported versions

The latest release and `main`.
