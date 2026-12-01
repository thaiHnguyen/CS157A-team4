
<%--
    staff-members.jsp
    FR 1.3.1 - Manage Members and Memberships

    Staff functionality:
    1. View registered members
    2. Edit member contact information
    3. View membership history
    4. Update membership tier, dates and status
    5. Cancel individual memberships
    6. Deactivate member accounts
    7. Reactivate member accounts

    Uses transactions, staff authorization,
    prepared statements and CSRF protection.
--%>

<%@ include file="/WEB-INF/jspf/common.jspf" %>

<%
    // Require an authenticated staff account.
    if (userId == null) {
        response.sendRedirect(ctx + "/login.jsp");
        return;
    }

    if (!"STAFF".equals(role)) {
        response.sendError(403, "Staff access required.");
        return;
    }

    // CSRF token for management forms.
    String csrfToken =
        (String) session.getAttribute("staffMembersCsrf");

    if (csrfToken == null) {
        csrfToken = UUID.randomUUID().toString();
        session.setAttribute("staffMembersCsrf", csrfToken);
    }

    String error = null;
    String action = param(request, "action");
    boolean isPost =
        "POST".equalsIgnoreCase(request.getMethod());

    Integer editingId = toInt(param(request, "edit"));
    Integer membershipEditId =
        toInt(param(request, "editMembership"));
    Integer membershipMemberId =
        toInt(param(request, "memberId"));

    String editName = "";
    String editEmail = "";
    String editPhone = "";
    String editEmergency = "";

    String tierValue = "";
    String startValue = "";
    String endValue = "";
    String statusValue = "";

    // ========================================
    // HANDLE STAFF MANAGEMENT ACTIONS
    // ========================================

    if (isPost) {

        if (!csrfToken.equals(
                request.getParameter("csrfToken"))) {

            response.sendError(403, "Invalid form token.");
            return;
        }

        Integer targetMemberId =
            toInt(param(request, "memberId"));

        if (targetMemberId == null || targetMemberId <= 0) {

            error = "Invalid member ID.";

        } else {

            Connection con = null;

            try {
                con = getConnection();
                con.setAutoCommit(false);

                // Verify the staff account in MySQL.
                boolean validStaff = false;

                try (PreparedStatement ps =
                        con.prepareStatement(
                            "SELECT 1 FROM Staff s "
                            + "JOIN UserAccount u "
                            + "ON u.UserId = s.UserId "
                            + "WHERE s.UserId = ? "
                            + "AND u.Role = 'STAFF' "
                            + "AND u.IsActive = 1")) {

                    ps.setInt(1, userId);

                    try (ResultSet rs = ps.executeQuery()) {
                        validStaff = rs.next();
                    }
                }

                if (!validStaff) {
                    rollback(con);
                    response.sendError(
                        403, "Staff access required."
                    );
                    return;
                }

                UserAccountDAO accountDAO =
                    new UserAccountDAO(con);

                MemberDAO memberDAO =
                    new MemberDAO(con);

                MembershipDAO membershipDAO =
                    new MembershipDAO(con);

                // Lock the member before making changes.
                if (!memberDAO.lockById(targetMemberId)) {
                    throw new IllegalArgumentException(
                        "Selected member does not exist."
                    );
                }

                UserAccount targetAccount =
                    accountDAO.findMemberById(targetMemberId);

                if (targetAccount == null) {
                    throw new IllegalArgumentException(
                        "Selected member account was not found."
                    );
                }

                // ========================================
                // UPDATE MEMBER CONTACT INFORMATION
                // ========================================

                if ("updateMember".equals(action)) {

                    editingId = targetMemberId;

                    editName = param(request, "name");

                    editEmail = param(request, "email")
                        .toLowerCase(Locale.ROOT);

                    editPhone = param(request, "phone");

                    editEmergency =
                        param(request, "emergency");

                    if (editName.isEmpty()
                            || editName.length() > 120) {

                        throw new IllegalArgumentException(
                            "Name must contain 1 to 120 characters."
                        );
                    }

                    if (editEmail.length() > 120
                            || !editEmail.matches(
                                "[^@\\s]+@[^@\\s]+\\.[^@\\s]+")) {

                        throw new IllegalArgumentException(
                            "Enter a valid email address."
                        );
                    }

                    if (!validPhone(editPhone)) {
                        throw new IllegalArgumentException(
                            "Enter a valid phone number."
                        );
                    }

                    if (!editEmergency.isEmpty()
                            && !validPhone(editEmergency)) {

                        throw new IllegalArgumentException(
                            "Enter a valid emergency phone."
                        );
                    }

                    if (!accountDAO.updateMemberForStaff(
                            targetMemberId,
                            editName,
                            editEmail,
                            editPhone)) {

                        throw new IllegalArgumentException(
                            "Could not update the member."
                        );
                    }

                    memberDAO.updateEmergencyPhoneForStaff(
                        targetMemberId,
                        editEmergency.isEmpty()
                            ? null : editEmergency
                    );

                    con.commit();

                    session.setAttribute(
                        "flash",
                        "ok:Member information updated successfully."
                    );

                    response.sendRedirect(
                        ctx + "/staff-members.jsp?edit="
                        + targetMemberId
                    );
                    return;

                // ========================================
                // UPDATE MEMBERSHIP INFORMATION
                // ========================================

                } else if ("updateMembership".equals(action)) {

                    Integer membershipId =
                        toInt(param(request, "membershipId"));

                    Integer tierId =
                        toInt(param(request, "tierId"));

                    LocalDate startDate =
                        toDate(param(request, "startDate"));

                    LocalDate endDate =
                        toDate(param(request, "endDate"));

                    String status = param(request, "status");

                    membershipEditId = membershipId;
                    membershipMemberId = targetMemberId;

                    tierValue = param(request, "tierId");
                    startValue = param(request, "startDate");
                    endValue = param(request, "endDate");
                    statusValue = status;

                    if (membershipId == null
                            || membershipId <= 0) {

                        throw new IllegalArgumentException(
                            "Invalid membership ID."
                        );
                    }

                    if (tierId == null || tierId <= 0) {
                        throw new IllegalArgumentException(
                            "Select a membership tier."
                        );
                    }

                    if (startDate == null
                            || endDate == null
                            || !endDate.isAfter(startDate)) {

                        throw new IllegalArgumentException(
                            "End date must be after start date."
                        );
                    }

                    if (!"ACTIVE".equals(status)
                            && !"EXPIRED".equals(status)
                            && !"CANCELLED".equals(status)) {

                        throw new IllegalArgumentException(
                            "Invalid membership status."
                        );
                    }

                    Membership existing =
                        membershipDAO.findForStaff(
                            membershipId, targetMemberId
                        );

                    if (existing == null) {
                        throw new IllegalArgumentException(
                            "Membership not found."
                        );
                    }

                    MembershipTier tier =
                        new MembershipTierDAO(con)
                            .findById(tierId);

                    if (tier == null) {
                        throw new IllegalArgumentException(
                            "Selected tier does not exist."
                        );
                    }

                    boolean updated =
                        membershipDAO.updateForStaff(
                            membershipId,
                            targetMemberId,
                            tierId,
                            startDate,
                            endDate,
                            status,
                            userId
                        );

                    if (!updated) {
                        throw new IllegalArgumentException(
                            "Could not update membership."
                        );
                    }

                    con.commit();

                    session.setAttribute(
                        "flash",
                        "ok:Membership updated successfully. "
                        + "UpdatedBy records your staff ID."
                    );

                    response.sendRedirect(
                        ctx + "/staff-members.jsp?view="
                        + targetMemberId
                        + "#membership-history"
                    );
                    return;

                // ========================================
                // CANCEL MEMBERSHIP
                // ========================================

                } else if ("cancelMembership".equals(action)) {

                    Integer membershipId =
                        toInt(param(request, "membershipId"));

                    if (membershipId == null
                            || membershipId <= 0) {

                        throw new IllegalArgumentException(
                            "Invalid membership ID."
                        );
                    }

                    Membership existing =
                        membershipDAO.findForStaff(
                            membershipId, targetMemberId
                        );

                    if (existing == null) {
                        throw new IllegalArgumentException(
                            "Membership does not belong to this member."
                        );
                    }

                    if (!membershipDAO.cancelForStaff(
                            membershipId,
                            targetMemberId,
                            userId)) {

                        throw new IllegalArgumentException(
                            "Membership is already cancelled."
                        );
                    }

                    con.commit();

                    session.setAttribute(
                        "flash",
                        "ok:Membership cancelled successfully."
                    );

                    response.sendRedirect(
                        ctx + "/staff-members.jsp?view="
                        + targetMemberId
                        + "#membership-history"
                    );
                    return;

                // ========================================
                // FR 1.3.1 - DEACTIVATE MEMBER ACCOUNT
                // ========================================

                } else if ("deactivateAccount".equals(action)) {

                    if (!targetAccount.isActive()) {
                        throw new IllegalArgumentException(
                            "This member account is already deactivated."
                        );
                    }

                    boolean changed =
                        accountDAO.updateMemberActiveStatus(
                            targetMemberId, false
                        );

                    if (!changed) {
                        throw new IllegalArgumentException(
                            "Account could not be deactivated."
                        );
                    }

                    con.commit();

                    session.setAttribute(
                        "flash",
                        "ok:Member account deactivated successfully."
                    );

                    response.sendRedirect(
                        ctx + "/staff-members.jsp"
                    );
                    return;

                // ========================================
                // FR 1.3.1 - REACTIVATE MEMBER ACCOUNT
                // ========================================

                } else if ("reactivateAccount".equals(action)) {

                    if (targetAccount.isActive()) {
                        throw new IllegalArgumentException(
                            "This member account is already active."
                        );
                    }

                    boolean changed =
                        accountDAO.updateMemberActiveStatus(
                            targetMemberId, true
                        );

                    if (!changed) {
                        throw new IllegalArgumentException(
                            "Account could not be reactivated."
                        );
                    }

                    con.commit();

                    session.setAttribute(
                        "flash",
                        "ok:Member account reactivated successfully."
                    );

                    response.sendRedirect(
                        ctx + "/staff-members.jsp"
                    );
                    return;

                } else {

                    throw new IllegalArgumentException(
                        "Unknown management action."
                    );
                }

            } catch (SQLIntegrityConstraintViolationException ex) {

                rollback(con);

                error = "The submitted information conflicts "
                    + "with an existing database record.";

            } catch (IllegalArgumentException ex) {

                rollback(con);
                error = ex.getMessage();

            } catch (Exception ex) {

                rollback(con);
                log("Staff member management failed", ex);

                error = "Could not save changes. "
                    + "Please check the submitted information.";

            } finally {

                close(con);
            }
        }
    }

    // ========================================
    // LOAD MEMBER AND MEMBERSHIP INFORMATION
    // ========================================

    List<UserAccount> members = new ArrayList<>();

    Map<Integer, Membership> activeMemberships =
        new HashMap<>();

    List<MembershipTier> tiers = new ArrayList<>();

    List<Membership> membershipHistory =
        new ArrayList<>();

    UserAccount selectedMember = null;
    Membership selectedMembership = null;

    Integer viewMemberId =
        toInt(param(request, "view"));

    if (membershipMemberId != null) {
        viewMemberId = membershipMemberId;
    }

    if (editingId != null) {
        viewMemberId = editingId;
    }

    String loadError = null;

    try (Connection con = getConnection()) {

        // Recheck staff authorization.
        boolean validStaff;

        try (PreparedStatement ps =
                con.prepareStatement(
                    "SELECT 1 FROM Staff s "
                    + "JOIN UserAccount u "
                    + "ON u.UserId = s.UserId "
                    + "WHERE s.UserId = ? "
                    + "AND u.Role = 'STAFF' "
                    + "AND u.IsActive = 1")) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                validStaff = rs.next();
            }
        }

        if (!validStaff) {
            response.sendError(403, "Staff access required.");
            return;
        }

        UserAccountDAO accounts =
            new UserAccountDAO(con);

        MembershipDAO memberships =
            new MembershipDAO(con);

        MemberDAO memberDAO =
            new MemberDAO(con);

        members = accounts.findAllMembers();

        tiers = new MembershipTierDAO(con).findAll();

        for (UserAccount member : members) {

            Membership active =
                memberships.findActive(member.getUserId());

            if (active != null) {
                activeMemberships.put(
                    member.getUserId(), active
                );
            }
        }

        if (viewMemberId != null) {

            selectedMember =
                accounts.findMemberById(viewMemberId);

            if (selectedMember == null) {

                if (error == null) {
                    error = "Selected member not found.";
                }

            } else {

                membershipHistory =
                    memberships.findAllForMember(viewMemberId);

                if (editingId != null
                        && editingId.equals(viewMemberId)
                        && (!isPost
                            || !"updateMember".equals(action))) {

                    Member extra =
                        memberDAO.findById(viewMemberId);

                    editName = selectedMember.getName();
                    editEmail = selectedMember.getEmail();

                    editPhone =
                        selectedMember.getPhone() == null
                        ? "" : selectedMember.getPhone();

                    editEmergency =
                        extra == null
                        || extra.getEmergencyPhone() == null
                        ? "" : extra.getEmergencyPhone();
                }

                if (membershipEditId != null) {

                    selectedMembership =
                        memberships.findForStaff(
                            membershipEditId, viewMemberId
                        );

                    if (selectedMembership == null) {

                        if (error == null) {
                            error = "Selected membership not found.";
                        }

                    } else if (!isPost
                            || !"updateMembership".equals(action)) {

                        tierValue = String.valueOf(
                            selectedMembership.getTierId()
                        );

                        startValue =
                            selectedMembership.getStartDate()
                                .toString();

                        endValue =
                            selectedMembership.getEndDate()
                                .toString();

                        statusValue =
                            selectedMembership.getStatus();
                    }
                }
            }
        }

    } catch (Exception ex) {

        log("Could not load staff management page", ex);

        loadError = "Unable to load member information. "
            + "Check the database connection.";
    }

    int activeAccountCount = 0;

    for (UserAccount member : members) {
        if (member.isActive()) {
            activeAccountCount++;
        }
    }
%>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">

    <meta name="viewport"
          content="width=device-width, initial-scale=1">

    <title>Manage Members - FitTrack</title>

    <link rel="stylesheet"
          href="<%= ctx %>/css/style.css">

    <style>
        .staff-container {
            max-width: 1150px;
            margin: 30px auto;
            padding: 0 20px 50px;
        }

        .staff-heading {
            margin-bottom: 24px;
        }

        .staff-heading h1 {
            margin-bottom: 8px;
        }

        .staff-card {
            background: white;
            border: 1px solid #e5e7eb;
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 25px;
        }

        .staff-card h2 {
            margin-top: 0;
        }

        .staff-table-wrap {
            overflow-x: auto;
        }

        .staff-table {
            width: 100%;
            border-collapse: collapse;
        }

        .staff-table th,
        .staff-table td {
            padding: 12px;
            border-bottom: 1px solid #e5e7eb;
            text-align: left;
            vertical-align: middle;
        }

        .staff-table th {
            background: #f9fafb;
        }

        .staff-table tr:hover td {
            background: #f9fafb;
        }

        .staff-summary {
            display: flex;
            gap: 16px;
            flex-wrap: wrap;
            margin-bottom: 24px;
        }

        .summary-card {
            flex: 1;
            min-width: 180px;
            padding: 20px;
            border: 1px solid #e5e7eb;
            border-radius: 12px;
            background: white;
        }

        .summary-label,
        .staff-note {
            color: #6b7280;
            font-size: 14px;
        }

        .summary-number {
            font-size: 30px;
            font-weight: 700;
            margin-top: 8px;
        }

        .staff-badge {
            display: inline-block;
            padding: 5px 10px;
            border-radius: 20px;
            font-size: 12px;
            font-weight: 600;
        }

        .staff-badge.active {
            background: #dcfce7;
            color: #166534;
        }

        .staff-badge.inactive {
            background: #f3f4f6;
            color: #4b5563;
        }

        .staff-badge.disabled {
            background: #fee2e2;
            color: #991b1b;
        }

        .staff-error {
            padding: 14px;
            background: #fef2f2;
            color: #991b1b;
            border-radius: 8px;
            margin-bottom: 20px;
        }

        .edit-grid {
            display: grid;
            grid-template-columns: repeat(2, minmax(0, 1fr));
            gap: 16px;
        }

        .edit-grid label {
            display: block;
            margin-bottom: 6px;
        }

        .edit-grid input,
        .edit-grid select {
            width: 100%;
            box-sizing: border-box;
            padding: 10px;
            border: 1px solid #d1d5db;
            border-radius: 6px;
            font: inherit;
        }

        .edit-actions {
            grid-column: 1 / -1;
            display: flex;
            gap: 16px;
            align-items: center;
        }

        .action-links {
            display: flex;
            gap: 10px;
            flex-wrap: wrap;
            align-items: center;
        }

        .inline-form {
            display: inline;
        }

        .btn-danger {
            padding: 7px 12px;
            border: 1px solid #b91c1c;
            background: white;
            color: #b91c1c;
            border-radius: 6px;
            cursor: pointer;
        }

        .btn-danger:hover {
            background: #fef2f2;
        }

        .btn-reactivate {
            padding: 7px 12px;
            border: 1px solid #047857;
            background: white;
            color: #047857;
            border-radius: 6px;
            cursor: pointer;
        }

        .btn-reactivate:hover {
            background: #ecfdf5;
        }

        .account-action {
            white-space: nowrap;
        }

        .account-action button {
            font: inherit;
            font-size: 13px;
        }

        @media (max-width: 650px) {
            .edit-grid {
                grid-template-columns: 1fr;
            }
        }
    </style>
</head>

<body>

<%@ include file="/WEB-INF/jspf/topbar.jspf" %>

<main class="staff-container">

    <div class="staff-heading">

        <h1>Manage Members &amp; Memberships</h1>

        <p class="staff-note">
            View members, update profiles, manage memberships,
            and activate or deactivate member accounts.
        </p>

    </div>

    <% if (error != null) { %>
        <div class="staff-error" role="alert">
            <%= esc(error) %>
        </div>
    <% } %>

    <% if (loadError != null) { %>

        <div class="staff-error" role="alert">
            <%= esc(loadError) %>
        </div>

    <% } else { %>

        <%-- EDIT MEMBER --%>

        <% if (selectedMember != null
                && editingId != null
                && editingId.equals(selectedMember.getUserId())) { %>

        <section class="staff-card" id="edit-member">

            <h2>
                Edit Member #<%= selectedMember.getUserId() %>
            </h2>

            <form method="post"
                  action="<%= ctx %>/staff-members.jsp"
                  class="edit-grid">

                <input type="hidden"
                       name="csrfToken"
                       value="<%= esc(csrfToken) %>">

                <input type="hidden"
                       name="action"
                       value="updateMember">

                <input type="hidden"
                       name="memberId"
                       value="<%= selectedMember.getUserId() %>">

                <div>
                    <label for="name">Full name</label>
                    <input id="name" type="text" name="name"
                           maxlength="120" required
                           value="<%= esc(editName) %>">
                </div>

                <div>
                    <label for="email">Email</label>
                    <input id="email" type="email" name="email"
                           maxlength="120" required
                           value="<%= esc(editEmail) %>">
                </div>

                <div>
                    <label for="phone">Phone</label>
                    <input id="phone" type="tel" name="phone"
                           maxlength="20" required
                           value="<%= esc(editPhone) %>">
                </div>

                <div>
                    <label for="emergency">
                        Emergency phone (optional)
                    </label>

                    <input id="emergency" type="tel"
                           name="emergency" maxlength="20"
                           value="<%= esc(editEmergency) %>">
                </div>

                <div class="edit-actions">

                    <button class="btn" type="submit">
                        Save Member Changes
                    </button>

                    <a href="<%= ctx %>/staff-members.jsp">
                        Cancel Edit
                    </a>

                </div>

            </form>

        </section>
        <% } %>

        <%-- SUMMARY --%>

        <div class="staff-summary">

            <div class="summary-card">
                <div class="summary-label">Total Members</div>
                <div class="summary-number">
                    <%= members.size() %>
                </div>
            </div>

            <div class="summary-card">
                <div class="summary-label">
                    Active Accounts
                </div>
                <div class="summary-number">
                    <%= activeAccountCount %>
                </div>
            </div>

            <div class="summary-card">
                <div class="summary-label">
                    Deactivated Accounts
                </div>
                <div class="summary-number">
                    <%= members.size() - activeAccountCount %>
                </div>
            </div>

        </div>

        <%-- REGISTERED MEMBERS --%>

        <section class="staff-card">

            <h2>Registered Members</h2>

            <div class="staff-table-wrap">

                <table class="staff-table">

                    <thead>
                        <tr>
                            <th>ID</th>
                            <th>Name</th>
                            <th>Email</th>
                            <th>Phone</th>
                            <th>Tier</th>
                            <th>Membership</th>
                            <th>End Date</th>
                            <th>Account</th>
                            <th>Actions</th>
                        </tr>
                    </thead>

                    <tbody>

                    <% for (UserAccount member : members) {

                        Membership active =
                            activeMemberships.get(
                                member.getUserId()
                            );
                    %>

                        <tr>

                            <td><%= member.getUserId() %></td>

                            <td><%= esc(member.getName()) %></td>

                            <td><%= esc(member.getEmail()) %></td>

                            <td><%= esc(member.getPhone()) %></td>

                            <td>
                                <%= active == null
                                    ? "None"
                                    : esc(active.getTierName()) %>
                            </td>

                            <td>
                                <% if (active != null) { %>

                                    <span class="staff-badge active">
                                        Active
                                    </span>

                                <% } else { %>

                                    <span class="staff-badge inactive">
                                        No Active Membership
                                    </span>

                                <% } %>
                            </td>

                            <td>
                                <%= active == null
                                    ? "-"
                                    : day(active.getEndDate()) %>
                            </td>

                            <%-- ACCOUNT STATUS --%>

                            <td>
                                <% if (member.isActive()) { %>

                                    <span class="staff-badge active">
                                        Active
                                    </span>

                                <% } else { %>

                                    <span class="staff-badge disabled">
                                        Deactivated
                                    </span>

                                <% } %>
                            </td>

                            <%-- ACCOUNT ACTIONS --%>

                            <td>

                                <div class="action-links">

                                    <a href="<%= ctx %>/staff-members.jsp?edit=<%= member.getUserId() %>#edit-member">
                                        Edit Member
                                    </a>

                                    <a href="<%= ctx %>/staff-members.jsp?view=<%= member.getUserId() %>#membership-history">
                                        Memberships
                                    </a>

                                    <% if (member.isActive()) { %>

                                        <form method="post"
                                              class="inline-form account-action"
                                              action="<%= ctx %>/staff-members.jsp"
                                              onsubmit="return confirm('Deactivate this member account? The member will no longer be able to sign in.');">

                                            <input type="hidden"
                                                   name="csrfToken"
                                                   value="<%= esc(csrfToken) %>">

                                            <input type="hidden"
                                                   name="action"
                                                   value="deactivateAccount">

                                            <input type="hidden"
                                                   name="memberId"
                                                   value="<%= member.getUserId() %>">

                                            <button type="submit"
                                                    class="btn-danger">
                                                Deactivate Account
                                            </button>

                                        </form>

                                    <% } else { %>

                                        <form method="post"
                                              class="inline-form account-action"
                                              action="<%= ctx %>/staff-members.jsp">

                                            <input type="hidden"
                                                   name="csrfToken"
                                                   value="<%= esc(csrfToken) %>">

                                            <input type="hidden"
                                                   name="action"
                                                   value="reactivateAccount">

                                            <input type="hidden"
                                                   name="memberId"
                                                   value="<%= member.getUserId() %>">

                                            <button type="submit"
                                                    class="btn-reactivate">
                                                Reactivate Account
                                            </button>

                                        </form>

                                    <% } %>

                                </div>

                            </td>

                        </tr>

                    <% } %>

                    <% if (members.isEmpty()) { %>

                        <tr>
                            <td colspan="9">
                                No registered members found.
                            </td>
                        </tr>

                    <% } %>

                    </tbody>
                </table>

            </div>

        </section>

        <%-- MEMBERSHIP HISTORY --%>

        <% if (selectedMember != null) { %>

        <section class="staff-card" id="membership-history">

            <h2>
                Membership History -
                <%= esc(selectedMember.getName()) %>
            </h2>

            <p class="staff-note">
                Member ID: <%= selectedMember.getUserId() %>
            </p>

            <div class="staff-table-wrap">

                <table class="staff-table">

                    <thead>
                        <tr>
                            <th>Membership ID</th>
                            <th>Tier</th>
                            <th>Start Date</th>
                            <th>End Date</th>
                            <th>Status</th>
                            <th>Paid</th>
                            <th>Actions</th>
                        </tr>
                    </thead>

                    <tbody>

                    <% for (Membership m : membershipHistory) { %>

                        <tr>

                            <td><%= m.getMembershipId() %></td>

                            <td><%= esc(m.getTierName()) %></td>

                            <td><%= day(m.getStartDate()) %></td>

                            <td><%= day(m.getEndDate()) %></td>

                            <td><%= esc(m.getDisplayStatus()) %></td>

                            <td><%= money(m.getTotalPaid()) %></td>

                            <td>

                                <div class="action-links">

                                    <a href="<%= ctx %>/staff-members.jsp?memberId=<%= selectedMember.getUserId() %>&amp;editMembership=<%= m.getMembershipId() %>#edit-membership">
                                        Edit Membership
                                    </a>

                                    <% if (!"CANCELLED".equals(
                                            m.getStatus())) { %>

                                        <form method="post"
                                              class="inline-form"
                                              action="<%= ctx %>/staff-members.jsp"
                                              onsubmit="return confirm('Cancel this membership? Existing payment records will remain unchanged.');">

                                            <input type="hidden"
                                                   name="csrfToken"
                                                   value="<%= esc(csrfToken) %>">

                                            <input type="hidden"
                                                   name="action"
                                                   value="cancelMembership">

                                            <input type="hidden"
                                                   name="memberId"
                                                   value="<%= selectedMember.getUserId() %>">

                                            <input type="hidden"
                                                   name="membershipId"
                                                   value="<%= m.getMembershipId() %>">

                                            <button class="btn-danger"
                                                    type="submit">
                                                Cancel Membership
                                            </button>

                                        </form>

                                    <% } %>

                                </div>

                            </td>

                        </tr>

                    <% } %>

                    <% if (membershipHistory.isEmpty()) { %>

                        <tr>
                            <td colspan="7">
                                No membership records found.
                            </td>
                        </tr>

                    <% } %>

                    </tbody>

                </table>

            </div>

        </section>

        <% } %>

        <%-- EDIT MEMBERSHIP FORM --%>

        <% if (selectedMembership != null
                && selectedMember != null) { %>

        <section class="staff-card" id="edit-membership">

            <h2>
                Edit Membership
                #<%= selectedMembership.getMembershipId() %>
            </h2>

            <p class="staff-note">
                Member: <%= esc(selectedMember.getName()) %>.
                Your staff ID will be recorded in UpdatedBy.
            </p>

            <form method="post"
                  action="<%= ctx %>/staff-members.jsp"
                  class="edit-grid">

                <input type="hidden"
                       name="csrfToken"
                       value="<%= esc(csrfToken) %>">

                <input type="hidden"
                       name="action"
                       value="updateMembership">

                <input type="hidden"
                       name="memberId"
                       value="<%= selectedMember.getUserId() %>">

                <input type="hidden"
                       name="membershipId"
                       value="<%= selectedMembership.getMembershipId() %>">

                <div>
                    <label for="tierId">
                        Membership Tier
                    </label>

                    <select id="tierId" name="tierId" required>

                        <option value="">Select tier</option>

                        <% for (MembershipTier t : tiers) { %>

                            <option value="<%= t.getTierId() %>"
                                <%= String.valueOf(
                                        t.getTierId()
                                    ).equals(tierValue)
                                    ? "selected" : "" %>>

                                <%= esc(t.getTierName()) %>
                                - <%= money(t.getFee()) %>

                            </option>

                        <% } %>

                    </select>
                </div>

                <div>
                    <label for="status">
                        Membership Status
                    </label>

                    <select id="status" name="status" required>

                        <option value="ACTIVE"
                            <%= "ACTIVE".equals(statusValue)
                                ? "selected" : "" %>>
                            ACTIVE
                        </option>

                        <option value="EXPIRED"
                            <%= "EXPIRED".equals(statusValue)
                                ? "selected" : "" %>>
                            EXPIRED
                        </option>

                        <option value="CANCELLED"
                            <%= "CANCELLED".equals(statusValue)
                                ? "selected" : "" %>>
                            CANCELLED
                        </option>

                    </select>
                </div>

                <div>
                    <label for="startDate">Start Date</label>

                    <input type="date"
                           id="startDate"
                           name="startDate"
                           required
                           value="<%= esc(startValue) %>">
                </div>

                <div>
                    <label for="endDate">End Date</label>

                    <input type="date"
                           id="endDate"
                           name="endDate"
                           required
                           value="<%= esc(endValue) %>">
                </div>

                <div class="edit-actions">

                    <button class="btn" type="submit">
                        Save Membership Changes
                    </button>

                    <a href="<%= ctx %>/staff-members.jsp?view=<%= selectedMember.getUserId() %>#membership-history">
                        Cancel Edit
                    </a>

                </div>

            </form>

        </section>

        <% } %>

    <% } %>

</main>

</body>
</html>
