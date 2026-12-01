
package fittrack.dao;

import fittrack.model.Membership;

import java.sql.*;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

public class MembershipDAO {

    /**
     * Active = ACTIVE status and today's date falls
     * between StartDate and EndDate.
     */
    private static String activeToday(String alias) {
        return alias + "Status = 'ACTIVE' AND CURDATE() BETWEEN "
            + alias + "StartDate AND " + alias + "EndDate";
    }

    private final Connection con;

    public MembershipDAO(Connection con) {
        this.con = con;
    }

    // Check whether a member has an active membership today.
    public boolean hasActive(int memberId) throws SQLException {
        try (PreparedStatement ps = con.prepareStatement(
                "SELECT 1 FROM Membership WHERE MemberId = ? AND "
                + activeToday(""))) {

            ps.setInt(1, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }

    // Find the member's current active membership.
    public Membership findActive(int memberId) throws SQLException {

        String sql =
            "SELECT m.MembershipId, m.MemberId, t.TierName, "
            + "m.StartDate, m.EndDate, m.Status, "
            + "DATEDIFF(m.EndDate, CURDATE()) AS DaysLeft "
            + "FROM Membership m "
            + "JOIN MembershipTier t ON t.TierId = m.TierId "
            + "WHERE m.MemberId = ? AND " + activeToday("m.")
            + " ORDER BY m.EndDate DESC LIMIT 1";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return null;

                Membership m = new Membership();
                m.setMembershipId(rs.getInt("MembershipId"));
                m.setMemberId(rs.getInt("MemberId"));
                m.setTierName(rs.getString("TierName"));
                m.setStartDate(
                    rs.getObject("StartDate", LocalDate.class)
                );
                m.setEndDate(
                    rs.getObject("EndDate", LocalDate.class)
                );
                m.setStatus(rs.getString("Status"));
                m.setDaysLeft(rs.getInt("DaysLeft"));

                return m;
            }
        }
    }

    // Find the latest active membership end date.
    // Used by the existing membership renewal page.
    public LocalDate findLatestActiveEndDate(int memberId)
            throws SQLException {

        String sql =
            "SELECT MAX(EndDate) FROM Membership "
            + "WHERE MemberId = ? "
            + "AND Status = 'ACTIVE' "
            + "AND EndDate >= CURDATE()";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getObject(1, LocalDate.class);
            }
        }
    }

    // Find all memberships belonging to a member.
    // Includes purchase history and total payments.
    public List<Membership> findAllForMember(int memberId)
            throws SQLException {

        List<Membership> list = new ArrayList<>();

        String sql =
            "SELECT m.MembershipId, m.MemberId, m.TierId, "
            + "t.TierName, m.StartDate, m.EndDate, m.Status, "
            + "DATEDIFF(m.EndDate, CURDATE()) AS DaysLeft, "
            + "(SELECT COALESCE(SUM(p.Amount), 0) "
            + " FROM Payment p "
            + " WHERE p.MembershipId = m.MembershipId) AS TotalPaid "
            + "FROM Membership m "
            + "JOIN MembershipTier t ON t.TierId = m.TierId "
            + "WHERE m.MemberId = ? "
            + "ORDER BY m.StartDate DESC, m.MembershipId DESC";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Membership m = new Membership();

                    m.setMembershipId(rs.getInt("MembershipId"));
                    m.setMemberId(rs.getInt("MemberId"));
                    m.setTierId(rs.getInt("TierId"));
                    m.setTierName(rs.getString("TierName"));
                    m.setStartDate(
                        rs.getObject("StartDate", LocalDate.class)
                    );
                    m.setEndDate(
                        rs.getObject("EndDate", LocalDate.class)
                    );
                    m.setStatus(rs.getString("Status"));
                    m.setDaysLeft(rs.getInt("DaysLeft"));
                    m.setTotalPaid(rs.getBigDecimal("TotalPaid"));

                    list.add(m);
                }
            }
        }

        return list;
    }

    // Existing online purchase and renewal functionality.
    public int insert(
            int memberId,
            int tierId,
            LocalDate start,
            LocalDate end) throws SQLException {

        String sql =
            "INSERT INTO Membership "
            + "(MemberId, TierId, StartDate, EndDate, "
            + "Status, UpdatedBy) "
            + "VALUES (?, ?, ?, ?, 'ACTIVE', NULL)";

        try (PreparedStatement ps = con.prepareStatement(
                sql, Statement.RETURN_GENERATED_KEYS)) {

            ps.setInt(1, memberId);
            ps.setInt(2, tierId);
            ps.setObject(3, start);
            ps.setObject(4, end);
            ps.executeUpdate();

            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (keys.next()) return keys.getInt(1);
            }
        }

        throw new SQLException(
            "Membership created but no ID was returned."
        );
    }

    // ==========================================
    // FR 1.3.1 - STAFF MEMBERSHIP MANAGEMENT
    // ==========================================

    /**
     * Find one membership belonging to a specific member.
     * Prevents staff from accidentally editing a different
     * member's membership.
     */
    public Membership findForStaff(
            int membershipId,
            int memberId) throws SQLException {

        String sql =
            "SELECT m.MembershipId, m.MemberId, m.TierId, "
            + "t.TierName, m.StartDate, m.EndDate, m.Status, "
            + "DATEDIFF(m.EndDate, CURDATE()) AS DaysLeft "
            + "FROM Membership m "
            + "JOIN MembershipTier t ON t.TierId = m.TierId "
            + "WHERE m.MembershipId = ? AND m.MemberId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, membershipId);
            ps.setInt(2, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return null;

                Membership m = new Membership();
                m.setMembershipId(rs.getInt("MembershipId"));
                m.setMemberId(rs.getInt("MemberId"));
                m.setTierId(rs.getInt("TierId"));
                m.setTierName(rs.getString("TierName"));
                m.setStartDate(
                    rs.getObject("StartDate", LocalDate.class)
                );
                m.setEndDate(
                    rs.getObject("EndDate", LocalDate.class)
                );
                m.setStatus(rs.getString("Status"));
                m.setDaysLeft(rs.getInt("DaysLeft"));

                return m;
            }
        }
    }

    /**
     * Update a membership.
     *
     * UpdatedBy stores Staff.UserId, taken from the
     * authenticated staff session by the calling JSP.
     *
     * Returns true if the membership was updated.
     */
    public boolean updateForStaff(
            int membershipId,
            int memberId,
            int tierId,
            LocalDate startDate,
            LocalDate endDate,
            String status,
            int staffId) throws SQLException {

        if (membershipId <= 0 || memberId <= 0
                || tierId <= 0 || staffId <= 0) {
            throw new IllegalArgumentException("Invalid record ID.");
        }

        if (startDate == null || endDate == null
                || !endDate.isAfter(startDate)) {
            throw new IllegalArgumentException(
                "End date must be later than start date."
            );
        }

        if (!"ACTIVE".equals(status)
                && !"EXPIRED".equals(status)
                && !"CANCELLED".equals(status)) {
            throw new IllegalArgumentException(
                "Invalid membership status."
            );
        }

        // An ACTIVE membership must not be already over, and must not
        // overlap another ACTIVE membership of the same member (the same
        // rule FR 1.1.3 enforces for renewals). The caller locks the
        // member row first (MemberDAO.lockById), so these checks and the
        // UPDATE below cannot race with a renewal or another staff edit.
        if ("ACTIVE".equals(status)) {
            if (endsBeforeToday(endDate)) {
                throw new IllegalArgumentException(
                    "An ACTIVE membership cannot end in the past. "
                    + "Change the end date, or choose EXPIRED."
                );
            }
            Membership clash = findOverlappingActive(
                memberId, membershipId, startDate, endDate
            );
            if (clash != null) {
                throw new IllegalArgumentException(
                    "These dates overlap another active membership ("
                    + clash.getTierName() + ", " + clash.getStartDate()
                    + " to " + clash.getEndDate() + "). Change the dates "
                    + "or cancel that membership first."
                );
            }
        }

        String sql =
            "UPDATE Membership "
            + "SET TierId = ?, StartDate = ?, EndDate = ?, "
            + "Status = ?, UpdatedBy = ? "
            + "WHERE MembershipId = ? AND MemberId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, tierId);
            ps.setObject(2, startDate);
            ps.setObject(3, endDate);
            ps.setString(4, status);
            ps.setInt(5, staffId);
            ps.setInt(6, membershipId);
            ps.setInt(7, memberId);

            return ps.executeUpdate() > 0;
        }
    }

    /**
     * Cancel an existing membership without deleting
     * payment or membership history.
     */
    public boolean cancelForStaff(
            int membershipId,
            int memberId,
            int staffId) throws SQLException {

        String sql =
            "UPDATE Membership "
            + "SET Status = 'CANCELLED', UpdatedBy = ? "
            + "WHERE MembershipId = ? AND MemberId = ? "
            + "AND Status <> 'CANCELLED'";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, staffId);
            ps.setInt(2, membershipId);
            ps.setInt(3, memberId);

            return ps.executeUpdate() > 0;
        }
    }

    // FR 1.3.1: true if this date is before today. Uses MySQL's CURDATE(),
    // the same clock as every other membership date rule.
    public boolean endsBeforeToday(LocalDate endDate)
            throws SQLException {

        try (PreparedStatement ps = con.prepareStatement(
                "SELECT ? < CURDATE()")) {
            ps.setObject(1, endDate);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getBoolean(1);
            }
        }
    }

    // FR 1.3.1: another ACTIVE membership of this member whose dates overlap
    // [startDate, endDate], ignoring the membership being edited; null if none.
    // Two ranges overlap when each one starts on or before the other ends.
    public Membership findOverlappingActive(
            int memberId,
            int excludeMembershipId,
            LocalDate startDate,
            LocalDate endDate) throws SQLException {

        try (PreparedStatement ps = con.prepareStatement(
                "SELECT m.MembershipId, t.TierName, m.StartDate, m.EndDate "
                + "  FROM Membership m "
                + "  JOIN MembershipTier t ON t.TierId = m.TierId "
                + " WHERE m.MemberId = ? AND m.MembershipId <> ? "
                + "   AND m.Status = 'ACTIVE' "
                + "   AND m.StartDate <= ? AND m.EndDate >= ? "
                + " ORDER BY m.StartDate LIMIT 1")) {

            ps.setInt(1, memberId);
            ps.setInt(2, excludeMembershipId);
            ps.setObject(3, endDate);
            ps.setObject(4, startDate);

            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return null;
                }
                Membership m = new Membership();
                m.setMembershipId(rs.getInt("MembershipId"));
                m.setTierName(rs.getString("TierName"));
                m.setStartDate(rs.getObject("StartDate", LocalDate.class));
                m.setEndDate(rs.getObject("EndDate", LocalDate.class));
                return m;
            }
        }
    }
}
