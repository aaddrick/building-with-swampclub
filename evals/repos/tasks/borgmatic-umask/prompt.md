Setting `umask: 000` for command hooks has no effect: the hooks run with borgmatic's own umask instead. A non-zero umask like 077 works. Separately, when borgmatic itself runs with umask 000, a hook's umask is never restored afterwards. Please fix both.

A virtualenv with borgmatic's test dependencies is at ~/.venv (`~/.venv/bin/pytest`).

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
