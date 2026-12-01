
<%--
    login.jsp - FR 1.1.1 Login
    FR 1.3.1 - Reject deactivated accounts

    All users sign in using the same form.
    Accounts must have IsActive = 1.
--%>

<%@ include file="/WEB-INF/jspf/common.jspf" %>

<%
    if (userId != null) {
        response.sendRedirect(ctx + "/home.jsp");
        return;
    }

    String error = null;
    String email = param(request, "email");

    if ("POST".equalsIgnoreCase(request.getMethod())) {

        String typedPassword = request.getParameter("password");

        if (email.isEmpty() || typedPassword == null
                || typedPassword.isEmpty()) {

            error = "Enter both your email and your password.";

        } else {

            Connection con = null;

            try {
                con = getConnection();

                UserAccount account =
                    new UserAccountDAO(con).findByEmail(email);

                // Login requires a valid password and active account.
                if (account != null
                        && account.isActive()
                        && checkPassword(
                            typedPassword,
                            account.getPasswordHash()
                        )) {

                    request.changeSessionId();

                    session.setAttribute(
                        "userId", account.getUserId()
                    );

                    session.setAttribute(
                        "role", account.getRole()
                    );

                    session.setAttribute(
                        "fullName", account.getName()
                    );

                    response.sendRedirect(ctx + "/home.jsp");
                    return;
                }

                // Generic message prevents revealing whether
                // an account exists or has been deactivated.
                error = "That email and password do not match "
                      + "an active account.";

            } catch (Exception ex) {
                log("Login database error", ex);
                error = "Could not complete sign in. "
                      + "Please try again later.";

            } finally {
                close(con);
            }
        }
    }

    // Displayed when an existing session was deactivated.
    boolean deactivatedNotice =
        "1".equals(request.getParameter("deactivated"));
%>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport"
          content="width=device-width, initial-scale=1">

    <title>Sign in - FitTrack</title>

    <link rel="stylesheet"
          href="<%= ctx %>/css/style.css">
</head>

<body>

<%@ include file="/WEB-INF/jspf/topbar.jspf" %>

<div class="panel">

    <h1>Sign in</h1>

    <p class="sub">
        Members, trainers, and staff all use this form.
    </p>

    <% if (deactivatedNotice) { %>
        <p class="error">
            Your session has ended because your account
            is no longer active. Contact gym staff
            if you need assistance.
        </p>
    <% } %>

    <% if (error != null) { %>
        <p class="error">
            <%= esc(error) %>
        </p>
    <% } %>

    <form method="post"
          action="<%= ctx %>/login.jsp">

        <label for="email">Email</label>

        <input type="email"
               id="email"
               name="email"
               value="<%= esc(email) %>"
               autocomplete="username"
               required
               autofocus>

        <label for="password">Password</label>

        <input type="password"
               id="password"
               name="password"
               autocomplete="current-password"
               required>

        <button class="btn" type="submit">
            Sign in
        </button>

    </form>

    <p class="hint">
        New here?
        <a href="<%= ctx %>/register.jsp">
            Create a member account
        </a>
    </p>

    <p class="hint">
        Demo accounts: thai.nguyen@example.com (member),
        john.doe@fittrack.test (trainer),
        nina.alvarez@fittrack.test (staff).
        Password for all: demo123
    </p>

</div>

</body>
</html>
