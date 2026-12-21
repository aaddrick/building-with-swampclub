HTTP probes configured with `body_file` are sent with `Transfer-Encoding: chunked`. Some servers, older lighttpd for one, answer 411 Length Required. Please send a Content-Length for body_file requests, and send an empty body when the file is empty.

Go and the module dependencies are already installed.

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
