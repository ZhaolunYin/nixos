{
    services.open-webui = {
        enable = true;
        port = 2003;
        host = "0.0.0.0";
        environment = {
            ENABLE_PERSISTENT_CONFIG = "False";
            RESET_CONFIG_ON_START = "True";

            OPENAI_API_BASE_URL = "http://127.0.0.1:2001/v1";
            OPENAI_API_KEY = "dummy";

            ENABLE_SIGNUP = "True";
            DEFAULT_USER_ROLE = "user";
            BYPASS_MODEL_ACCESS_CONTROL = "True";

            ENABLE_WEB_SEARCH = "True";
            WEB_SEARCH = "always";
            WEB_SEARCH_CONFIRMATION = "False";
            WEB_SEARCH_ENGINE = "searxng";
            SEARXNG_QUERY_URL = "http://127.0.0.1:2002/search?q=<query>";
            SEARXNG_LANGUAGE = "all";
            WEB_SEARCH_RESULT_COUNT = "10";
            WEB_SEARCH_CONCURRENT_REQUESTS = "0";
            WEB_SEARCH_TRUST_ENV = "True";
            BYPASS_WEB_SEARCH_EMBEDDING_AND_RETRIEVAL = "False";
            BYPASS_WEB_SEARCH_WEB_LOADER = "False";
            ENABLE_PYODIDE_FILE_PERSISTENCE = "True";
        };
    };
}

