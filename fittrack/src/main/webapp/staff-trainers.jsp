
<%--
    staff-trainers.jsp
    FR 1.3.3 - Manage Trainers

    Staff can:
    1. View trainer profiles
    2. Add new trainers
    3. Edit trainer information
    4. Optionally change trainer passwords

    SQL statements are handled by DAO classes.
    Uses staff authorization, CSRF protection,
    and database transactions.
--%>

<%@ include file="/WEB-INF/jspf/common.jspf" %>

<%
    // ========================================
    // STAFF AUTHORIZATION
    // ========================================

    if (userId == null) {
        response.sendRedirect(ctx + "/login.jsp");
        return;
    }

    if (!"STAFF".equals(role)) {
        response.sendError(403, "Staff access required.");
        return;
    }

    String csrfToken =
        (String) session.getAttribute("staffTrainersCsrf");

    if (csrfToken == null) {
        csrfToken = java.util.UUID.randomUUID().toString();
        session.setAttribute("staffTrainersCsrf", csrfToken);
    }

    boolean isPost =
        "POST".equalsIgnoreCase(request.getMethod());

    String action = param(request, "action");
    String error = null;
    String loadError = null;

    Integer editingId = toInt(param(request, "edit"));

    // Form values
    String formName = "";
    String formEmail = "";
    String formPhone = "";
    String formDob = "";
    String formBio = "";
    String formHireDate = "";

    boolean showAddForm =
        "1".equals(param(request, "add"));

    // ========================================
    // PROCESS CREATE / UPDATE
    // ========================================

    if (isPost) {

        if (!csrfToken.equals(
                request.getParameter("csrfToken"))) {
            response.sendError(403, "Invalid form token.");
            return;
        }

        formName = param(request, "name");
        formEmail = param(request, "email")
            .toLowerCase(java.util.Locale.ROOT);
        formPhone = param(request, "phone");
        formDob = param(request, "dob");
        formBio = param(request, "bio");
        formHireDate = param(request, "hireDate");

        String password = request.getParameter("password");

        boolean adding = "addTrainer".equals(action);
        boolean updating = "updateTrainer".equals(action);

        Integer trainerId =
            toInt(param(request, "trainerId"));

        if (adding) {
            showAddForm = true;
            editingId = null;
        } else if (updating) {
            editingId = trainerId;
        }

        java.sql.Connection con = null;

        try {
            if (!adding && !updating) {
                throw new IllegalArgumentException(
                    "Unknown trainer management action."
                );
            }

            // Validate submitted information.
            if (formName.isEmpty()
                    || formName.length() > 120) {
                throw new IllegalArgumentException(
                    "Name must contain 1 to 120 characters."
                );
            }

            if (formEmail.length() > 120
                    || !formEmail.matches(
                        "[^@\\s]+@[^@\\s]+\\.[^@\\s]+")) {
                throw new IllegalArgumentException(
                    "Enter a valid email address."
                );
            }

            if (!validPhone(formPhone)) {
                throw new IllegalArgumentException(
                    "Enter a valid phone number."
                );
            }

            java.time.LocalDate dob = toDate(formDob);
            java.time.LocalDate hireDate =
                toDate(formHireDate);

            if (dob == null
                    || !dob.isBefore(
                        java.time.LocalDate.now())) {
                throw new IllegalArgumentException(
                    "Enter a valid date of birth in the past."
                );
            }

            if (hireDate == null) {
                throw new IllegalArgumentException(
                    "Enter a valid hire date."
                );
            }

            if (formBio.length() > 5000) {
                throw new IllegalArgumentException(
                    "Biography is too long."
                );
            }

            if (adding && (password == null
                    || password.length() < 6)) {
                throw new IllegalArgumentException(
                    "Password must contain at least 6 characters."
                );
            }

            if (updating && password != null
                    && !password.isEmpty()
                    && password.length() < 6) {
                throw new IllegalArgumentException(
                    "New password must contain at least 6 characters."
                );
            }

            if (updating && (trainerId == null
                    || trainerId <= 0)) {
                throw new IllegalArgumentException(
                    "Invalid trainer ID."
                );
            }

            // ========================================
            // START DATABASE TRANSACTION
            // ========================================

            con = getConnection();
            con.setAutoCommit(false);

            // Staff authorization is handled by StaffDAO.
            fittrack.dao.StaffDAO staffDAO =
                new fittrack.dao.StaffDAO(con);

            if (!staffDAO.isActiveStaff(userId)) {
                throw new SecurityException(
                    "Staff access required."
                );
            }

            fittrack.dao.UserAccountDAO accountDAO =
                new fittrack.dao.UserAccountDAO(con);

            fittrack.dao.TrainerDAO trainerDAO =
                new fittrack.dao.TrainerDAO(con);

            // ========================================
            // ADD TRAINER
            // ========================================

            if (adding) {

                if (accountDAO.emailExists(formEmail)) {
                    throw new IllegalArgumentException(
                        "An account with this email already exists."
                    );
                }

                fittrack.model.UserAccount account =
                    new fittrack.model.UserAccount();

                account.setName(formName);
                account.setEmail(formEmail);
                account.setPhone(formPhone);
                account.setDateOfBirth(dob);
                account.setRole("TRAINER");
                account.setActive(true);

                account.setPasswordHash(
                    hashPassword(password)
                );

                // Create UserAccount first.
                int newId = accountDAO.insert(account);

                // Create linked Trainer record.
                trainerDAO.insert(
                    newId,
                    formBio,
                    hireDate,
                    userId
                );

                con.commit();

                session.setAttribute(
                    "flash",
                    "ok:Trainer added successfully."
                );

                response.sendRedirect(
                    ctx + "/staff-trainers.jsp?edit="
                    + newId + "#trainer-form"
                );
                return;

            // ========================================
            // UPDATE TRAINER
            // ========================================

            } else {

                fittrack.model.Trainer existing =
                    trainerDAO.findById(trainerId);

                if (existing == null) {
                    throw new IllegalArgumentException(
                        "Selected trainer does not exist."
                    );
                }

                // Update UserAccount information.
                boolean accountUpdated =
                    accountDAO.updateTrainerForStaff(
                        trainerId,
                        formName,
                        formEmail,
                        formPhone,
                        dob
                    );

                if (!accountUpdated) {
                    throw new IllegalArgumentException(
                        "Could not update trainer account."
                    );
                }

                // Update Trainer information.
                boolean trainerUpdated =
                    trainerDAO.update(
                        trainerId,
                        formBio,
                        hireDate
                    );

                if (!trainerUpdated) {
                    throw new IllegalArgumentException(
                        "Could not update trainer profile."
                    );
                }

                // Change password only if provided.
                if (password != null
                        && !password.isEmpty()) {

                    boolean passwordUpdated =
                        accountDAO.updateTrainerPassword(
                            trainerId,
                            hashPassword(password)
                        );

                    if (!passwordUpdated) {
                        throw new IllegalArgumentException(
                            "Could not update trainer password."
                        );
                    }
                }

                con.commit();

                session.setAttribute(
                    "flash",
                    "ok:Trainer updated successfully."
                );

                response.sendRedirect(
                    ctx + "/staff-trainers.jsp?edit="
                    + trainerId + "#trainer-form"
                );
                return;
            }

        } catch (SecurityException ex) {
            rollback(con);
            response.sendError(403, "Staff access required.");
            return;

        } catch (
            java.sql.SQLIntegrityConstraintViolationException ex
        ) {
            rollback(con);
            error = "This information conflicts with "
                + "an existing database record.";

        } catch (IllegalArgumentException ex) {
            rollback(con);
            error = ex.getMessage();

        } catch (Exception ex) {
            rollback(con);
            log("Trainer management failed", ex);
            error = "Could not save trainer information. "
                + "Please check the submitted details.";

        } finally {
            close(con);
        }
    }

    // ========================================
    // LOAD TRAINER INFORMATION
    // ========================================

    java.util.List<fittrack.model.Trainer> trainers =
        new java.util.ArrayList<>();

    fittrack.model.Trainer selectedTrainer = null;

    try (java.sql.Connection con = getConnection()) {

        // Authorization handled by StaffDAO.
        fittrack.dao.StaffDAO staffDAO =
            new fittrack.dao.StaffDAO(con);

        if (!staffDAO.isActiveStaff(userId)) {
            response.sendError(
                403, "Staff access required."
            );
            return;
        }

        fittrack.dao.TrainerDAO trainerDAO =
            new fittrack.dao.TrainerDAO(con);

        trainers = trainerDAO.findAllProfiles();

        if (editingId != null) {

            selectedTrainer =
                trainerDAO.findById(editingId);

            if (selectedTrainer == null) {
                if (error == null) {
                    error = "Selected trainer not found.";
                }

            } else if (!isPost
                    || !"updateTrainer".equals(action)) {

                // Populate edit form from database.
                formName = selectedTrainer.getName();
                formEmail = selectedTrainer.getEmail();

                formPhone =
                    selectedTrainer.getPhone() == null
                    ? "" : selectedTrainer.getPhone();

                formDob =
                    selectedTrainer.getDateOfBirth() == null
                    ? ""
                    : selectedTrainer.getDateOfBirth().toString();

                formBio =
                    selectedTrainer.getBio() == null
                    ? "" : selectedTrainer.getBio();

                formHireDate =
                    selectedTrainer.getHireDate() == null
                    ? ""
                    : selectedTrainer.getHireDate().toString();
            }
        }

    } catch (Exception ex) {
        log("Could not load trainer information", ex);
        loadError = "Unable to load trainer information. "
            + "Check the database connection.";
    }
%>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport"
          content="width=device-width, initial-scale=1">

    <title>Manage Trainers - FitTrack</title>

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

        .staff-note {
            color: #6b7280;
            font-size: 14px;
        }

        .staff-error {
            padding: 14px;
            background: #fef2f2;
            color: #991b1b;
            border-radius: 8px;
            margin-bottom: 20px;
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
            text-align: left;
            border-bottom: 1px solid #e5e7eb;
            vertical-align: middle;
        }

        .staff-table th {
            background: #f9fafb;
        }

        .staff-table tr:hover td {
            background: #f9fafb;
        }

        .edit-grid {
            display: grid;
            grid-template-columns:
                repeat(2, minmax(0, 1fr));
            gap: 16px;
        }

        .edit-grid label {
            display: block;
            margin-bottom: 6px;
        }

        .edit-grid input,
        .edit-grid textarea {
            width: 100%;
            box-sizing: border-box;
            padding: 10px;
            border: 1px solid #d1d5db;
            border-radius: 6px;
            font: inherit;
        }

        .full-width {
            grid-column: 1 / -1;
        }

        .edit-actions {
            grid-column: 1 / -1;
            display: flex;
            align-items: center;
            gap: 16px;
        }

        .header-actions {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 16px;
            flex-wrap: wrap;
        }

        .action-links {
            display: flex;
            gap: 10px;
            flex-wrap: wrap;
        }

        @media (max-width: 650px) {
            .edit-grid {
                grid-template-columns: 1fr;
            }

            .full-width,
            .edit-actions {
                grid-column: 1;
            }
        }
    </style>
</head>

<body>

<%@ include file="/WEB-INF/jspf/topbar.jspf" %>

<main class="staff-container">

    <div class="staff-heading header-actions">

        <div>
            <h1>Manage Trainers</h1>

            <p class="staff-note">
                Add trainers, view profiles and update
                trainer information.
            </p>
        </div>

        <a class="btn"
           href="<%= ctx %>/staff-trainers.jsp?add=1#trainer-form">
            Add New Trainer
        </a>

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

        <%-- ADD / EDIT TRAINER FORM --%>

        <% if (showAddForm || selectedTrainer != null) {

            boolean isEditing =
                selectedTrainer != null && !showAddForm;
        %>

        <section class="staff-card" id="trainer-form">

            <h2>
                <%= isEditing
                    ? "Edit Trainer #"
                      + selectedTrainer.getUserId()
                    : "Add New Trainer" %>
            </h2>

            <p class="staff-note">
                <%= isEditing
                    ? "Update the trainer profile. Leave the "
                      + "password blank to keep the current password."
                    : "Enter the information for the new trainer." %>
            </p>

            <form method="post"
                  action="<%= ctx %>/staff-trainers.jsp"
                  class="edit-grid">

                <input type="hidden"
                       name="csrfToken"
                       value="<%= esc(csrfToken) %>">

                <input type="hidden"
                       name="action"
                       value="<%= isEditing
                           ? "updateTrainer"
                           : "addTrainer" %>">

                <% if (isEditing) { %>
                    <input type="hidden"
                           name="trainerId"
                           value="<%= selectedTrainer.getUserId() %>">
                <% } %>

                <div>
                    <label for="name">Full Name</label>

                    <input type="text"
                           id="name"
                           name="name"
                           maxlength="120"
                           value="<%= esc(formName) %>"
                           required>
                </div>

                <div>
                    <label for="email">Email</label>

                    <input type="email"
                           id="email"
                           name="email"
                           maxlength="120"
                           value="<%= esc(formEmail) %>"
                           required>
                </div>

                <div>
                    <label for="phone">Phone</label>

                    <input type="tel"
                           id="phone"
                           name="phone"
                           maxlength="20"
                           value="<%= esc(formPhone) %>"
                           placeholder="408-555-0100"
                           required>
                </div>

                <div>
                    <label for="dob">Date of Birth</label>

                    <input type="date"
                           id="dob"
                           name="dob"
                           value="<%= esc(formDob) %>"
                           required>
                </div>

                <div>
                    <label for="hireDate">Hire Date</label>

                    <input type="date"
                           id="hireDate"
                           name="hireDate"
                           value="<%= esc(formHireDate) %>"
                           required>
                </div>

                <div>
                    <label for="password">
                        <%= isEditing
                            ? "New Password (optional)"
                            : "Password" %>
                    </label>

                    <input type="password"
                           id="password"
                           name="password"
                           minlength="6"
                           autocomplete="new-password"
                           <%= isEditing ? "" : "required" %>>

                    <% if (isEditing) { %>
                        <p class="staff-note">
                            Leave blank to keep the existing
                            password.
                        </p>
                    <% } %>
                </div>

                <div class="full-width">
                    <label for="bio">Biography</label>

                    <textarea id="bio"
                              name="bio"
                              rows="5"
                              maxlength="5000"
                              placeholder="Trainer biography"><%= esc(formBio) %></textarea>
                </div>

                <div class="edit-actions">
                    <button type="submit" class="btn">
                        <%= isEditing
                            ? "Save Trainer Changes"
                            : "Create Trainer" %>
                    </button>

                    <a href="<%= ctx %>/staff-trainers.jsp">
                        Cancel
                    </a>
                </div>

            </form>
        </section>

        <% } %>

        <%-- TRAINER LIST --%>

        <section class="staff-card">

            <h2>Registered Trainers</h2>

            <p class="staff-note">
                Total trainers:
                <%= trainers.size() %>
            </p>

            <div class="staff-table-wrap">
                <table class="staff-table">

                    <thead>
                        <tr>
                            <th>ID</th>
                            <th>Name</th>
                            <th>Email</th>
                            <th>Phone</th>
                            <th>Hire Date</th>
                            <th>Actions</th>
                        </tr>
                    </thead>

                    <tbody>
                        <% for (fittrack.model.Trainer trainer
                                : trainers) { %>

                        <tr>
                            <td>
                                <%= trainer.getUserId() %>
                            </td>

                            <td>
                                <%= esc(trainer.getName()) %>
                            </td>

                            <td>
                                <%= esc(trainer.getEmail()) %>
                            </td>

                            <td>
                                <%= esc(trainer.getPhone()) %>
                            </td>

                            <td>
                                <%= trainer.getHireDate() == null
                                    ? "-"
                                    : day(trainer.getHireDate()) %>
                            </td>

                            <td>
                                <div class="action-links">
                                    <a href="<%= ctx %>/staff-trainers.jsp?edit=<%= trainer.getUserId() %>#trainer-form">
                                        Edit Trainer
                                    </a>
                                </div>
                            </td>
                        </tr>

                        <% } %>

                        <% if (trainers.isEmpty()) { %>
                        <tr>
                            <td colspan="6">
                                No trainers found.
                            </td>
                        </tr>
                        <% } %>
                    </tbody>

                </table>
            </div>
        </section>

        <%-- TRAINER PROFILE DETAILS --%>

        <% if (selectedTrainer != null
                && !showAddForm) { %>

        <section class="staff-card">

            <h2>Trainer Profile</h2>

            <p>
                <strong>Name:</strong>
                <%= esc(selectedTrainer.getName()) %>
            </p>

            <p>
                <strong>Email:</strong>
                <%= esc(selectedTrainer.getEmail()) %>
            </p>

            <p>
                <strong>Phone:</strong>
                <%= esc(selectedTrainer.getPhone()) %>
            </p>

            <p>
                <strong>Date of Birth:</strong>
                <%= selectedTrainer.getDateOfBirth() == null
                    ? "-"
                    : day(selectedTrainer.getDateOfBirth()) %>
            </p>

            <p>
                <strong>Hire Date:</strong>
                <%= selectedTrainer.getHireDate() == null
                    ? "-"
                    : day(selectedTrainer.getHireDate()) %>
            </p>

            <p>
                <strong>Biography:</strong>
            </p>

            <p style="white-space: pre-wrap;">
                <%= esc(selectedTrainer.getBio()) %>
            </p>

            <p class="staff-note">
                Added By Staff ID:
                <%= selectedTrainer.getAddedBy() == null
                    ? "-"
                    : selectedTrainer.getAddedBy() %>
            </p>

        </section>
        <% } %>

    <% } %>

</main>
</body>
</html>
