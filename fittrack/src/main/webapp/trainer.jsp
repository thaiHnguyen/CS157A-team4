<%--
    trainer.jsp - FR 1.2.1 View Assigned Members and Classes
                  FR 1.2.2 Take Attendance
    A trainer sees the classes they lead (from today on) with how many spots
    are booked. ?classId=N also lists the members with a BOOKED spot in it.
    Data comes from ClassDAO.findLedBy and BookingDAO.findRoster.
    The TrainerId always comes from the session, and findRoster checks that
    this trainer leads the class, so another trainer's ClassId shows nothing.

    Mark attended (FR 1.2.2) posts back to this page and runs in one transaction:
        1. the trainer leads the class and attendance is open   ClassDAO.findAttendanceState
           (from 30 minutes before the start until the end of that day)
        2. lock the member's row, the same lock the member's own check-in
           takes, so the two cannot both record the same class   MemberDAO.lockById
        3. the member has a BOOKED booking for the class         BookingDAO.findByMemberAndClass
        4. not already marked (by the trainer or by checking in) AttendanceDAO.findForClass
        5. INSERT the Attendance row (CheckInTime = now)         AttendanceDAO.insert
--%>
<%@ include file="/WEB-INF/jspf/common.jspf" %>
<%
    if (userId == null) {
        response.sendRedirect(ctx + "/login.jsp");
        return;
    }
    if (!"TRAINER".equals(role)) {              // only trainers have assigned classes
        response.sendRedirect(ctx + "/home.jsp");
        return;
    }

    DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("h:mm a", Locale.US);

    //  mark attended (FR 1.2.2)
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        Integer classId = toInt(param(request, "classId"));
        Integer memberId = toInt(param(request, "memberId"));
        String error = null;
        String done = null;

        Connection con = null;
        try {
            con = getConnection();
            con.setAutoCommit(false);

            // 1. this trainer's class, and attendance is open
            String state = classId == null ? null
                : new ClassDAO(con).findAttendanceState(classId, userId);
            if (state == null) {
                error = "That class is not one of yours.";
            } else if ("NOT_YET".equals(state)) {
                error = "Attendance opens " + GymClass.CHECK_IN_OPENS_MINUTES_BEFORE
                    + " minutes before the class starts.";
            } else if ("CLOSED".equals(state)) {
                error = "Attendance can only be taken on the day of the class.";
            }

            // 2. lock the member, so a check-in at the same moment waits for us
            if (error == null && (memberId == null || !new MemberDAO(con).lockById(memberId))) {
                error = "That member could not be found.";
            }

            // 3. booked for this class
            Booking booking = null;
            if (error == null) {
                booking = new BookingDAO(con).findByMemberAndClass(memberId, classId);
                if (booking == null || !booking.isBooked()) {
                    error = "That member is not booked for this class.";
                }
            }

            // 4. not already marked
            AttendanceDAO attendance = new AttendanceDAO(con);
            if (error == null) {
                Attendance already = attendance.findForClass(memberId, classId);
                if (already != null) {
                    error = "Already marked present at " + already.getCheckInTime().format(CLOCK) + ".";
                }
            }

            // 5. record it
            if (error == null) {
                int attendanceId = attendance.insert(memberId, classId);
                done = attendance.findById(attendanceId).getCheckInTime().format(CLOCK);
                con.commit();
                session.setAttribute("flash", "ok:Marked present for "
                    + booking.getClassTitle() + " at " + done + ".");
            } else {
                con.rollback();
                session.setAttribute("flash", "error:" + error);
            }
        } catch (Exception e) {
            rollback(con);
            session.setAttribute("flash", "error:Could not record attendance: " + e.getMessage());
        } finally {
            close(con);
        }

        response.sendRedirect(ctx + "/trainer.jsp" + (classId == null ? "" : "?classId=" + classId));
        return;
    }

    Integer classId = toInt(param(request, "classId"));   // null = no class picked yet

    List<GymClass> myClasses = new ArrayList<>();
    List<RosterEntry> roster = new ArrayList<>();
    GymClass picked = null;
    String attendanceState = null;              // NOT_YET, OPEN, or CLOSED for the picked class
    String loadError = null;

    Connection con = null;
    try {
        con = getConnection();
        myClasses = new ClassDAO(con).findLedBy(userId);
        if (classId != null) {
            for (GymClass c : myClasses) {
                if (c.getClassId() == classId) picked = c;
            }
            if (picked != null) {
                roster = new BookingDAO(con).findRoster(userId, classId);
                attendanceState = new ClassDAO(con).findAttendanceState(classId, userId);
            }
        }
    } catch (Exception e) {
        loadError = "Could not load your classes: " + e.getMessage();
    } finally {
        close(con);
    }
%>
<!DOCTYPE html>
<html>

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>My classes - FitTrack</title>
    <link rel="stylesheet" href="<%= ctx %>/css/style.css">
</head>

<body>
<%@ include file="/WEB-INF/jspf/topbar.jspf" %>

    <div class="wrap">
    <main>
        <h1 class="page-title">My classes</h1>
    <% if (loadError != null) { %>
        <p class="error"><%= esc(loadError) %></p>
    <% } else { %>
        <p class="note">Classes you lead, from today on. Pick one to see who is booked and take attendance.</p>
        <table>
            <tr><th>When</th><th>Class</th><th>Room</th><th>Booked</th><th></th></tr>
    <%
            for (GymClass c : myClasses) {
    %>
            <tr>
                <td class="nowrap"><%= when(c.getStartTime()) %></td>
                <td><%= esc(c.getTitle()) %></td>
                <td><%= esc(c.getRoomNumber()) %></td>
                <td><%= c.getBooked() %> / <%= c.getCapacity() %></td>
                <td class="nowrap">
                    <a class="btn-quiet btn-sm" href="<%= ctx %>/trainer.jsp?classId=<%= c.getClassId() %>">Roster</a>
                </td>
            </tr>
    <%
            }
            if (myClasses.isEmpty()) {
    %>
            <tr><td colspan="5" class="muted">You have no upcoming classes.</td></tr>
    <%
            }
    %>
        </table>

    <%
            if (classId != null) {
                if (picked == null) {
    %>
        <p class="error">That class is not one of yours.</p>
    <%
                } else {
    %>
        <h2>Booked members: <%= esc(picked.getTitle()) %>, <%= when(picked.getStartTime()) %></h2>
    <%
                    if ("NOT_YET".equals(attendanceState)) {
    %>
        <p class="note">Attendance opens at <%= picked.getCheckInOpens().format(CLOCK) %>
            (<%= GymClass.CHECK_IN_OPENS_MINUTES_BEFORE %> minutes before the class starts).</p>
    <%
                    }
    %>
        <table>
            <tr><th>Name</th><th>Email</th><th>Phone</th><th>Booked at</th><th>Attendance</th></tr>
    <%
                    for (RosterEntry r : roster) {
    %>
            <tr>
                <td><%= esc(r.getName()) %></td>
                <td><%= esc(r.getEmail()) %></td>
                <td><%= esc(r.getPhone()) %></td>
                <td class="nowrap"><%= when(r.getBookedAt()) %></td>
                <td class="nowrap">
                <% if (r.isAttended()) { %>
                    <span class="muted">Present &#10003; <%= r.getAttendedAt().format(CLOCK) %></span>
                <% } else if ("OPEN".equals(attendanceState)) { %>
                    <form method="post" action="<%= ctx %>/trainer.jsp">
                        <input type="hidden" name="classId" value="<%= picked.getClassId() %>">
                        <input type="hidden" name="memberId" value="<%= r.getMemberId() %>">
                        <button class="btn btn-sm" type="submit">Mark attended</button>
                    </form>
                <% } else { %>
                    <span class="muted">Not marked</span>
                <% } %>
                </td>
            </tr>
    <%
                    }
                    if (roster.isEmpty()) {
    %>
            <tr><td colspan="5" class="muted">No one has booked this class yet.</td></tr>
    <%
                    }
    %>
        </table>
    <%
                }
            }
    %>
    <% } %>
    </main>
    </div>

    <footer>
        <div class="wrap">
            <p>FitTrack - CS157A Fall 2026 Project, Team 4.</p>
        </div>
    </footer>

</body>

</html>
