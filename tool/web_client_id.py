#!/usr/bin/env python3
"""Prints the web OAuth client id (client_type 3) from google-services.json.

Usage: web_client_id.py <google-services.json> <android package name>
Prints nothing if none is found.
"""
import json
import sys

path, package = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
clients = data.get("client", [])
# Prefer the entry for our package, but the web client is project-wide.
clients.sort(key=lambda c: c.get("client_info", {}).get("android_client_info", {}).get("package_name") != package)
for client in clients:
    for oauth in client.get("oauth_client", []):
        if oauth.get("client_type") == 3 and oauth.get("client_id"):
            print(oauth["client_id"])
            sys.exit(0)
    for svc in client.get("services", {}).get("appinvite_service", {}).get("other_platform_oauth_client", []):
        if svc.get("client_type") == 3 and svc.get("client_id"):
            print(svc["client_id"])
            sys.exit(0)
