# PostgreSQL + pgvector (shared instance used by atuin, miniflux, and future research DBs)
_: {
  services.postgresql = {
    enable = true;
    extensions = ps: [ps.pgvector];
  };
}
