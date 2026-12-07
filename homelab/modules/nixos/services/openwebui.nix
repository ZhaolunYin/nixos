{
    services.open-webui = {
        enable = true;
        port = 2003;
        host = "0.0.0.0";
        environment = {
            WEBUI_AUTH = "False";
            OPENAI_API_BASE_URL = "http://127.0.0.1:2001/v1";
            OPENAI_API_KEY = "sk-no-key-required";
        };
    };
}

