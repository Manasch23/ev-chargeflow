# Privacy

This project runs locally on your computer. The frontend, backend, and database use `127.0.0.1` (localhost).

## Keep these files private

- `backend/.env`: database login details.
- `.local/`: your database, credentials, and logs.
- `backend/.venv/`: the local Python environment.
- Any database dumps or exports containing personal data.

The first three paths are excluded by `.gitignore`. Check any exports before sharing them. Upload only project source files, not your entire local project folder. Records you add through the app stay in your local database and are not included in the source code.

## Demo use

Use sample information and a unique demo password. Demo access is intended for a college project running on localhost; it does not provide production authentication.

The map downloads OpenStreetMap tiles, so the tile provider receives normal network request information, including your IP address. Chart and map libraries are bundled with the project.
