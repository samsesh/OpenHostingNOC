def safe_redirect_target(rd, default="/"):
    """Return rd only when it is a local path, else default.

    rd comes from the request (query or form). A redirect to another site
    would let an attacker send the user to a page that looks like ours.
    """
    if not rd or not rd.startswith("/"):
        return default
    # "//host" and "/\host" are protocol-relative: the browser leaves our site.
    if rd.startswith("//") or "\\" in rd:
        return default
    # Browsers strip or reinterpret control characters.
    if any(ord(c) < 0x20 or ord(c) == 0x7f for c in rd):
        return default
    return rd
