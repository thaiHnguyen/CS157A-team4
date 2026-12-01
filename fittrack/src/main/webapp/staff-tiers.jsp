
<%--
    staff-tiers.jsp
    FR 1.3.2 - Manage Membership Tiers

    Features:
    - View existing membership tiers
    - Create new membership tiers
    - Edit membership tiers
    - Validate tier information
    - Restrict access to staff accounts
    - Protect forms against CSRF
    - Use transactions for database changes
--%>

<%@ page import="java.sql.*" %>
<%@ page import="java.math.BigDecimal" %>
<%@ page import="java.math.RoundingMode" %>
<%@ page import="java.util.List" %>
<%@ page import="java.util.ArrayList" %>
<%@ page import="java.util.UUID" %>
<%@ page import="fittrack.dao.MembershipTierDAO" %>
<%@ page import="fittrack.model.MembershipTier" %>

<%@ include file="/WEB-INF/jspf/common.jspf" %>

<%
    // ---------------------------------------
    // STAFF AUTHORIZATION
    // ---------------------------------------

    if (userId == null) {
        response.sendRedirect(ctx + "/login.jsp");
        return;
    }

    if (!"STAFF".equals(role)) {
        response.sendError(403, "Staff access required.");
        return;
    }

    // ---------------------------------------
    // CSRF TOKEN
    // ---------------------------------------

    String tiersCsrfToken =
        (String) session.getAttribute("staffTiersCsrf");

    if (tiersCsrfToken == null) {
        tiersCsrfToken = UUID.randomUUID().toString();
        session.setAttribute(
            "staffTiersCsrf", tiersCsrfToken);
    }

    // ---------------------------------------
    // PAGE STATE
    // ---------------------------------------

    String tiersError = null;
    String tiersLoadError = null;

    boolean tiersIsPost =
        "POST".equalsIgnoreCase(request.getMethod());

    String tiersAction = param(request, "action");

    Integer tiersEditId =
        toInt(param(request, "edit"));

    String tiersNameInput = "";
    String tiersLevelInput = "";
    String tiersFeeInput = "";
    String tiersDescriptionInput = "";

    boolean tiersShowForm =
        "new".equals(param(request, "mode"))
        || tiersEditId != null;

    // ---------------------------------------
    // PROCESS CREATE / UPDATE
    // ---------------------------------------

    if (tiersIsPost) {

        if (!tiersCsrfToken.equals(
                request.getParameter("csrfToken"))) {
            response.sendError(403, "Invalid form token.");
            return;
        }

        tiersShowForm = true;

        tiersNameInput =
            param(request, "tierName");

        tiersLevelInput =
            param(request, "tierLevel");

        tiersFeeInput =
            param(request, "fee");

        tiersDescriptionInput =
            param(request, "description");

        if ("updateTier".equals(tiersAction)) {
            tiersEditId =
                toInt(param(request, "tierId"));
        } else {
            tiersEditId = null;
        }

        try {

            if (!"createTier".equals(tiersAction)
                    && !"updateTier".equals(tiersAction)) {
                throw new IllegalArgumentException(
                    "Invalid management action.");
            }

            // Validate tier name.
            if (tiersNameInput.isEmpty()
                    || tiersNameInput.length() > 100) {
                throw new IllegalArgumentException(
                    "Tier name must contain 1 to 100 characters.");
            }

            // Validate description.
            if (tiersDescriptionInput.length() > 500) {
                throw new IllegalArgumentException(
                    "Description must not exceed 500 characters.");
            }

            // Validate level.
            int tiersParsedLevel;

            try {
                tiersParsedLevel =
                    Integer.parseInt(tiersLevelInput);
            } catch (NumberFormatException ex) {
                throw new IllegalArgumentException(
                    "Enter a valid tier level.");
            }

            if (tiersParsedLevel < 1) {
                throw new IllegalArgumentException(
                    "Tier level must be at least 1.");
            }

            // Validate membership fee.
            BigDecimal tiersParsedFee;

            try {
                tiersParsedFee =
                    new BigDecimal(tiersFeeInput);

                tiersParsedFee = tiersParsedFee.setScale(
                    2, RoundingMode.UNNECESSARY
                );

            } catch (NumberFormatException ex) {

                throw new IllegalArgumentException(
                    "Enter a valid membership fee.");

            } catch (ArithmeticException ex) {

                throw new IllegalArgumentException(
                    "Fee must have at most two decimal places.");
            }

            if (tiersParsedFee.compareTo(
                    BigDecimal.ZERO) < 0) {
                throw new IllegalArgumentException(
                    "Membership fee cannot be negative.");
            }

            if (tiersParsedFee.compareTo(
                    new BigDecimal("999999.99")) > 0) {
                throw new IllegalArgumentException(
                    "Membership fee exceeds the allowed limit.");
            }

            if ("updateTier".equals(tiersAction)
                    && (tiersEditId == null
                        || tiersEditId <= 0)) {
                throw new IllegalArgumentException(
                    "Invalid membership tier ID.");
            }

            // Build the model.
            MembershipTier tiersSubmitted =
                new MembershipTier();

            tiersSubmitted.setTierName(
                tiersNameInput);

            tiersSubmitted.setTierLevel(
                tiersParsedLevel);

            tiersSubmitted.setFee(
                tiersParsedFee);

            tiersSubmitted.setDescription(
                tiersDescriptionInput);

            if (tiersEditId != null) {
                tiersSubmitted.setTierId(
                    tiersEditId);
            }

            // -----------------------------------
            // DATABASE TRANSACTION
            // -----------------------------------

            try (Connection tiersCon =
                    getConnection()) {

                tiersCon.setAutoCommit(false);

                try {

                    // Recheck staff permissions.
                    boolean tiersValidStaff = false;

                    String tiersStaffSql =
                        "SELECT 1 FROM Staff s "
                        + "JOIN UserAccount u "
                        + "ON u.UserId = s.UserId "
                        + "WHERE s.UserId = ? "
                        + "AND u.Role = 'STAFF' "
                        + "AND u.IsActive = 1";

                    try (PreparedStatement tiersPs =
                            tiersCon.prepareStatement(
                                tiersStaffSql)) {

                        tiersPs.setInt(1, userId);

                        try (ResultSet tiersRs =
                                tiersPs.executeQuery()) {

                            tiersValidStaff =
                                tiersRs.next();
                        }
                    }

                    if (!tiersValidStaff) {
                        response.sendError(
                            403, "Staff access required.");
                        return;
                    }

                    MembershipTierDAO tiersDao =
                        new MembershipTierDAO(tiersCon);

                    if ("createTier".equals(
                            tiersAction)) {

                        tiersDao.create(
                            tiersSubmitted);

                    } else {

                        MembershipTier tiersExisting =
                            tiersDao.findById(
                                tiersEditId);

                        if (tiersExisting == null) {
                            throw new IllegalArgumentException(
                                "Membership tier not found.");
                        }

                        boolean tiersUpdated =
                            tiersDao.update(
                                tiersSubmitted);

                        if (!tiersUpdated) {
                            throw new SQLException(
                                "Unable to update membership tier.");
                        }
                    }

                    tiersCon.commit();

                } catch (Exception ex) {
                    tiersCon.rollback();
                    throw ex;
                }
            }

            String tiersSuccess =
                "createTier".equals(tiersAction)
                ? "Membership tier created successfully."
                : "Membership tier updated successfully.";

            session.setAttribute(
                "flash", "ok:" + tiersSuccess
            );

            response.sendRedirect(
                ctx + "/staff-tiers.jsp"
            );

            return;

        } catch (IllegalArgumentException ex) {

            tiersError = ex.getMessage();

        } catch (SQLIntegrityConstraintViolationException ex) {

            tiersError =
                "The submitted tier conflicts with "
                + "an existing database record.";

        } catch (SQLException ex) {

            if (ex.getMessage() != null
                    && ex.getMessage().contains(
                        "membership tier with this name")) {

                tiersError =
                    "A membership tier with this name "
                    + "already exists.";

            } else {

                log("Membership tier save failed", ex);

                tiersError =
                    "Unable to save membership tier. "
                    + "Check the database constraints.";
            }

        } catch (Exception ex) {

            log("Membership tier save failed", ex);

            tiersError =
                "An unexpected error occurred while "
                + "saving the membership tier.";
        }
    }

    // ---------------------------------------
    // LOAD TIERS FOR DISPLAY
    // ---------------------------------------

    List<MembershipTier> tiersList =
        new ArrayList<>();

    try (Connection tiersCon =
            getConnection()) {

        String tiersStaffSql =
            "SELECT 1 FROM Staff s "
            + "JOIN UserAccount u "
            + "ON u.UserId = s.UserId "
            + "WHERE s.UserId = ? "
            + "AND u.Role = 'STAFF' "
            + "AND u.IsActive = 1";

        boolean tiersValidStaff = false;

        try (PreparedStatement tiersPs =
                tiersCon.prepareStatement(
                    tiersStaffSql)) {

            tiersPs.setInt(1, userId);

            try (ResultSet tiersRs =
                    tiersPs.executeQuery()) {

                tiersValidStaff =
                    tiersRs.next();
            }
        }

        if (!tiersValidStaff) {
            response.sendError(
                403, "Staff access required.");
            return;
        }

        MembershipTierDAO tiersDao =
            new MembershipTierDAO(tiersCon);

        tiersList = tiersDao.findAll();

        // Fill the edit form using current values.
        if (tiersEditId != null) {

            MembershipTier tiersSelected =
                tiersDao.findById(
                    tiersEditId);

            if (tiersSelected == null) {

                if (tiersError == null) {
                    tiersError =
                        "Selected membership tier not found.";
                }

                tiersShowForm = false;

            } else if (!tiersIsPost) {

                tiersNameInput =
                    tiersSelected.getTierName();

                tiersLevelInput =
                    String.valueOf(
                        tiersSelected.getTierLevel());

                tiersFeeInput =
                    tiersSelected.getFee()
                        .toPlainString();

                tiersDescriptionInput =
                    tiersSelected.getDescription() == null
                    ? ""
                    : tiersSelected.getDescription();
            }
        }

    } catch (Exception ex) {

        log("Unable to load membership tiers", ex);

        tiersLoadError =
            "Unable to load membership tiers. "
            + "Check your database connection.";
    }
%>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport"
          content="width=device-width, initial-scale=1">

    <title>Manage Membership Tiers - FitTrack</title>

    <link rel="stylesheet"
          href="<%= ctx %>/css/style.css">

    <style>

        .tiers-container {
            max-width: 1150px;
            margin: 30px auto;
            padding: 0 20px 50px;
        }

        .tiers-header {
            margin-bottom: 25px;
        }

        .tiers-header h1 {
            margin-bottom: 8px;
        }

        .tiers-muted {
            color: #6b7280;
            font-size: 14px;
            line-height: 1.6;
        }

        .tiers-card {
            background: white;
            border: 1px solid #e5e7eb;
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 24px;
        }

        .tiers-card h2 {
            margin-top: 0;
        }

        .tiers-top-actions {
            display: flex;
            align-items: center;
            justify-content: space-between;
            flex-wrap: wrap;
            gap: 16px;
            margin-bottom: 20px;
        }

        .tiers-top-actions h2 {
            margin: 0;
        }

        .tiers-primary {
            display: inline-block;
            background: #2563eb;
            border: 1px solid #2563eb;
            color: white;
            padding: 10px 16px;
            border-radius: 7px;
            text-decoration: none;
            font: inherit;
            font-weight: 600;
            cursor: pointer;
        }

        .tiers-primary:hover {
            background: #1d4ed8;
            color: white;
        }

        .tiers-secondary {
            display: inline-block;
            padding: 8px 13px;
            border: 1px solid #d1d5db;
            border-radius: 7px;
            background: white;
            color: #1d4ed8;
            text-decoration: none;
            font-size: 13px;
            font-weight: 600;
        }

        .tiers-secondary:hover {
            background: #f9fafb;
        }

        .tiers-table-wrapper {
            overflow-x: auto;
        }

        .tiers-table {
            width: 100%;
            border-collapse: collapse;
        }

        .tiers-table th,
        .tiers-table td {
            padding: 13px 12px;
            border-bottom: 1px solid #e5e7eb;
            text-align: left;
            vertical-align: middle;
        }

        .tiers-table th {
            background: #f9fafb;
            color: #4b5563;
            font-size: 13px;
        }

        .tiers-table tr:hover td {
            background: #f9fafb;
        }

        .tiers-level {
            display: inline-block;
            padding: 5px 10px;
            background: #eff6ff;
            color: #1d4ed8;
            border-radius: 20px;
            font-weight: 600;
            font-size: 12px;
            white-space: nowrap;
        }

        .tiers-fee {
            font-weight: 700;
            white-space: nowrap;
        }

        .tiers-description {
            max-width: 350px;
            color: #4b5563;
            overflow-wrap: anywhere;
        }

        .tiers-error {
            background: #fef2f2;
            color: #991b1b;
            padding: 14px 16px;
            border-radius: 8px;
            margin-bottom: 20px;
        }

        .tiers-form {
            display: grid;
            grid-template-columns:
                repeat(2, minmax(0, 1fr));
            gap: 18px;
        }

        .tiers-field label {
            display: block;
            margin-bottom: 7px;
            font-weight: 600;
        }

        .tiers-field input,
        .tiers-field textarea {
            width: 100%;
            box-sizing: border-box;
            padding: 11px;
            border: 1px solid #d1d5db;
            border-radius: 7px;
            font: inherit;
        }

        .tiers-field input:focus,
        .tiers-field textarea:focus {
            outline: 2px solid #93c5fd;
            outline-offset: 1px;
        }

        .tiers-field textarea {
            min-height: 120px;
            resize: vertical;
        }

        .tiers-full {
            grid-column: 1 / -1;
        }

        .tiers-form-actions {
            display: flex;
            gap: 16px;
            align-items: center;
            flex-wrap: wrap;
        }

        .tiers-summary {
            display: flex;
            gap: 16px;
            margin-bottom: 24px;
        }

        .tiers-summary-card {
            background: white;
            border: 1px solid #e5e7eb;
            border-radius: 12px;
            padding: 20px;
            min-width: 180px;
        }

        .tiers-summary-value {
            font-size: 28px;
            font-weight: 700;
            margin-top: 5px;
        }

        @media (max-width: 650px) {

            .tiers-form {
                grid-template-columns: 1fr;
            }

            .tiers-full {
                grid-column: auto;
            }

            .tiers-card {
                padding: 16px;
            }
        }
    </style>

</head>

<body>

<%@ include file="/WEB-INF/jspf/topbar.jspf" %>

<main class="tiers-container">

    <header class="tiers-header">

        <h1>Manage Membership Tiers</h1>

        <p class="tiers-muted">
            Create and edit membership plans,
            update fees, and manage tier descriptions.
        </p>

    </header>

    <% if (tiersError != null) { %>

        <div class="tiers-error" role="alert">
            <%= esc(tiersError) %>
        </div>

    <% } %>

    <% if (tiersLoadError != null) { %>

        <div class="tiers-error" role="alert">
            <%= esc(tiersLoadError) %>
        </div>

    <% } else { %>

        <%-- SUMMARY --%>

        <div class="tiers-summary">

            <div class="tiers-summary-card">

                <div class="tiers-muted">
                    Total Membership Tiers
                </div>

                <div class="tiers-summary-value">
                    <%= tiersList.size() %>
                </div>

            </div>

        </div>

        <%-- MEMBERSHIP TIER LIST --%>

        <section class="tiers-card">

            <div class="tiers-top-actions">

                <h2>Available Membership Tiers</h2>

                <a class="tiers-primary"
                   href="<%= ctx %>/staff-tiers.jsp?mode=new#tier-form">
                    + Create New Tier
                </a>

            </div>

            <div class="tiers-table-wrapper">

                <table class="tiers-table">

                    <thead>

                        <tr>
                            <th>ID</th>
                            <th>Tier Name</th>
                            <th>Level</th>
                            <th>Fee</th>
                            <th>Description</th>
                            <th>Actions</th>
                        </tr>

                    </thead>

                    <tbody>

                    <% for (MembershipTier tiersItem
                            : tiersList) { %>

                        <tr>

                            <td>
                                <%= tiersItem.getTierId() %>
                            </td>

                            <td>
                                <strong>
                                    <%= esc(
                                        tiersItem.getTierName()) %>
                                </strong>
                            </td>

                            <td>

                                <span class="tiers-level">
                                    Level
                                    <%= tiersItem.getTierLevel() %>
                                </span>

                            </td>

                            <td class="tiers-fee">
                                <%= money(
                                    tiersItem.getFee()) %>
                            </td>

                            <td class="tiers-description">
                                <%= esc(
                                    tiersItem.getDescription() == null
                                    || tiersItem.getDescription().isEmpty()
                                    ? "-"
                                    : tiersItem.getDescription()
                                ) %>
                            </td>

                            <td>

                                <a class="tiers-secondary"
                                   href="<%= ctx %>/staff-tiers.jsp?edit=<%= tiersItem.getTierId() %>#tier-form">
                                    Edit Tier
                                </a>

                            </td>

                        </tr>

                    <% } %>

                    <% if (tiersList.isEmpty()) { %>

                        <tr>
                            <td colspan="6">
                                No membership tiers found.
                            </td>
                        </tr>

                    <% } %>

                    </tbody>

                </table>

            </div>

        </section>

        <%-- CREATE / EDIT FORM --%>

        <% if (tiersShowForm) { %>

            <section class="tiers-card"
                     id="tier-form">

                <h2>
                    <%= tiersEditId == null
                        ? "Create New Membership Tier"
                        : "Edit Membership Tier #" + tiersEditId %>
                </h2>

                <p class="tiers-muted">
                    Fee changes affect future membership
                    purchases and renewals. Existing payment
                    records are not changed.
                </p>

                <form class="tiers-form"
                      method="post"
                      action="<%= ctx %>/staff-tiers.jsp">

                    <input type="hidden"
                           name="csrfToken"
                           value="<%= esc(tiersCsrfToken) %>">

                    <input type="hidden"
                           name="action"
                           value="<%= tiersEditId == null
                               ? "createTier"
                               : "updateTier" %>">

                    <% if (tiersEditId != null) { %>

                        <input type="hidden"
                               name="tierId"
                               value="<%= tiersEditId %>">

                    <% } %>

                    <div class="tiers-field">

                        <label for="tierName">
                            Tier Name
                        </label>

                        <input type="text"
                               id="tierName"
                               name="tierName"
                               maxlength="100"
                               required
                               value="<%= esc(tiersNameInput) %>">

                    </div>

                    <div class="tiers-field">

                        <label for="tierLevel">
                            Tier Level
                        </label>

                        <input type="number"
                               id="tierLevel"
                               name="tierLevel"
                               min="1"
                               step="1"
                               required
                               value="<%= esc(tiersLevelInput) %>">

                    </div>

                    <div class="tiers-field">

                        <label for="fee">
                            Membership Fee ($)
                        </label>

                        <input type="number"
                               id="fee"
                               name="fee"
                               min="0"
                               max="999999.99"
                               step="0.01"
                               required
                               value="<%= esc(tiersFeeInput) %>">

                    </div>

                    <div class="tiers-field tiers-full">

                        <label for="description">
                            Description
                        </label>

                        <textarea id="description"
                                  name="description"
                                  maxlength="500"
                                  placeholder="Describe the benefits included with this membership tier."><%= esc(tiersDescriptionInput) %></textarea>

                    </div>

                    <div class="tiers-form-actions tiers-full">

                        <button class="tiers-primary"
                                type="submit">

                            <%= tiersEditId == null
                                ? "Create Tier"
                                : "Save Changes" %>

                        </button>

                        <a href="<%= ctx %>/staff-tiers.jsp">
                            Cancel
                        </a>

                    </div>

                </form>

            </section>

        <% } %>

    <% } %>

</main>

</body>
</html>
