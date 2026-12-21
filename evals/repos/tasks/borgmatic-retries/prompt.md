Since upgrading, with `retries: 2` in my config borgmatic runs every action three times, even when the first attempt succeeds. It used to retry only on failure. Please fix the regression.

A virtualenv with borgmatic's test dependencies is at ~/.venv (`~/.venv/bin/pytest`).

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
