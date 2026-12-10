# Zabbix setup notes

1. Copy `.env.example` to `.env`, replace both sample values with unique secrets, and restrict file permissions (`chmod 600 .env`). Do not commit the real `.env`.
2. Run `docker compose up -d` from this directory. The MySQL service enables `log_bin_trust_function_creators` so Zabbix can initialize schema triggers when binary logging is enabled. The web UI is published on host port 8088 by default; restrict TCP 8088 and 10051 to trusted networks. Do not expose the database port.
3. Use the Zabbix web UI to create/rotate the administrator password. Add hosts for shop, `accounts-pc`, Jenkins, and the Eid Rush host. Link the built-in Linux/Windows agent templates. Configure Zabbix Agent 2 on shop for active/passive checks and set the correct server address; the EC2 user_data uses active checks and metadata `EidRush`.
4. Create an auto-registration action with condition `Host metadata contains EidRush`; operations should add the Linux host group and link the Linux agent template.
5. Add an HTTP agent item for `http://<shop-host>:8080/health` (expected HTTP 200 / JSON `status: ok`) and a problem trigger for failed/unavailable checks. Add triggers for Linux CPU utilization >80% for 5 minutes, filesystem use >85%, and Jenkins service unavailable. Link the right OS template so the item keys match the installed Zabbix version.
6. Configure a Telegram media type and action, or email, in the UI. Store the token/chat ID in Zabbix secret fields, not in this repository. Include problem and recovery operations so a Resolved notification is sent.
7. Create a dashboard named **Fuchka Express War Room** with host availability, CPU/memory/filesystem graphs, and the current problem list. Export your configured dashboard/template from the UI into this directory after validating imports on your Zabbix version.

The official Zabbix images provide the server, web frontend, and database. Agent packages and templates must use a version compatible with the selected server release.
