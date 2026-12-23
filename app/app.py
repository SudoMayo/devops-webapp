import configparser
import os
import socket
from flask import Flask, jsonify

app = Flask(__name__)

CONFIG_PATH = os.environ.get("APP_CONFIG_PATH", "/opt/webapp/config/app.conf")
config = configparser.ConfigParser()
config.read(CONFIG_PATH)

APP_NAME = os.environ.get("APP_NAME", "DevOps-WebApp")
APP_ENV = os.environ.get("APP_ENV", "production")
APP_VERSION = config.get("app", "version", fallback="1.0.0")
WELCOME_MSG = config.get("app", "welcome_message", fallback="App is running.")


@app.route("/")
def home():
    return jsonify({
        "app": APP_NAME,
        "environment": APP_ENV,
        "version": APP_VERSION,
        "message": WELCOME_MSG,
        "host": socket.gethostname(),
    }), 200


@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "app": APP_NAME,
        "version": APP_VERSION,
    }), 200


if __name__ == "__main__":
    host = os.environ.get("APP_HOST", "127.0.0.1")
    port = int(os.environ.get("APP_PORT", "8000"))
    app.run(host=host, port=port)
