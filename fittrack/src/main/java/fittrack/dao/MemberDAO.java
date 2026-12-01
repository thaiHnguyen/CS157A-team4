
package fittrack.dao;

import fittrack.model.Member;

import java.sql.*;

/**
 * All SQL for the Member table.
 * Uses the caller's Connection.
 */
public class MemberDAO {

    private final Connection con;

    public MemberDAO(Connection con) {
        this.con = con;
    }

    /**
     * Lock the member row for transaction-safe changes.
     */
    public boolean lockById(int userId) throws SQLException {
        try (PreparedStatement ps = con.prepareStatement(
                "SELECT UserId FROM Member WHERE UserId = ? FOR UPDATE")) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }

    // Find a specific member.
    public Member findById(int userId) throws SQLException {
        try (PreparedStatement ps = con.prepareStatement(
                "SELECT UserId, EmergencyPhoneNumber "
                + "FROM Member WHERE UserId = ?")) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next()
                    ? new Member(
                        rs.getInt("UserId"),
                        rs.getString("EmergencyPhoneNumber")
                    )
                    : null;
            }
        }
    }

    // Add a new member row.
    public void insert(Member m) throws SQLException {
        try (PreparedStatement ps = con.prepareStatement(
                "INSERT INTO Member "
                + "(UserId, EmergencyPhoneNumber) VALUES (?, ?)")) {

            ps.setInt(1, m.getUserId());
            ps.setString(2, m.getEmergencyPhone());

            ps.executeUpdate();
        }
    }

    // Existing profile update functionality.
    public void updateEmergencyPhone(int userId, String phone)
            throws SQLException {

        try (PreparedStatement ps = con.prepareStatement(
                "UPDATE Member SET EmergencyPhoneNumber = ? "
                + "WHERE UserId = ?")) {

            ps.setString(1, phone);
            ps.setInt(2, userId);

            ps.executeUpdate();
        }
    }

    // ==========================================
    // FR 1.3.1 - STAFF MEMBER MANAGEMENT
    // ==========================================

    /**
     * Update a member's emergency contact number.
     * Caller handles the transaction.
     */
    public boolean updateEmergencyPhoneForStaff(
            int memberId,
            String phone) throws SQLException {

        String sql =
            "UPDATE Member "
            + "SET EmergencyPhoneNumber = ? "
            + "WHERE UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, phone);
            ps.setInt(2, memberId);

            return ps.executeUpdate() > 0;
        }
    }
}
