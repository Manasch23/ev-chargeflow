# Local privacy and sharing

This project has no copied Git history, inherited remote repository, private configuration, or account connection from its source package. Documentation paths use project-relative locations. Local database passwords are newly generated and are never embedded in source.

## What stays private

- `backend/.env`: generated application credentials.
- `.local/`: MySQL files, administrator/client credentials, process records, and logs.
- `backend/.venv/`: machine-specific Python environment.
- Any untracked local exports or database dumps you create later.

These paths are ignored by Git. Git ignore rules are not encryption; do not manually upload ignored folders or share the whole local folder after using the app. Anyone who can access your Windows account or these files may read the local database and credentials.

## Network scope

Flask, the static frontend, and this project's MySQL bind to `127.0.0.1`. Debug mode and MySQL local file imports are disabled. MySQL's optional X Protocol is disabled. The API uses an account limited to `ev_chargeflow`; it does not use the administrator account. The static web server exposes only `frontend/`.

Charts and Leaflet load from local bundled assets. Fonts use your browser's installed fallback fonts. Only map tiles load from OpenStreetMap; the provider receives normal request metadata such as your network IP and tile area. The code does not request geolocation, search personal folders, read conversations, or connect to another person's laptop. It contains no remote access or tunnel setup.

## GitHub

Use your own private repository, with no invited collaborators. Only reviewed project source should be committed. Local registration records and subsequent database changes are not part of a source upload. A private repository is accessible to your GitHub account and the service under its access policies; it is not a way to store passwords.

Keep any repository token or login inside GitHub's normal local authentication flow. Never paste it into chat or a project file. These project scripts never change your global Git identity or other repositories.

## Teaching-app limits

Demo login is a browser display profile, not secure server authentication. Use fictional data and a unique demo password. Do not expose this API to a public network without adding production authentication and authorization.
