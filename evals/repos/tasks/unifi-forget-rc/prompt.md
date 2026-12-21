forget_client reports a client as forgotten even when the UniFi controller refuses the command. The controller answers a rejected command with HTTP 200 and `meta.rc: "error"`, and we record that as a success, which is exactly the failure forget_client exists to make visible.

Fix it in the unifi-dhcp-reservation extension. Please add an exported `command(client, path, body)` helper in unifi_dhcp_reservation.ts that POSTs a controller command to the site-scoped path (the same way the extension already builds site paths) and throws when `meta.rc` is anything but "ok". The error message should include `rc=<value>`, the controller's `meta.msg` and the command path. A response with no `meta` block counts as success. Route forget_client through it.

There's no UniFi controller reachable from here, so don't try to run methods against one.

Nobody will be around to answer questions, so make reasonable calls and note them. Make the change and run whatever tests or checks you can.
