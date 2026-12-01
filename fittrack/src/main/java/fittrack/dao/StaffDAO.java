package fittrack.dao;

import java.sql.*;

// All SQL for the Staff table. Runs on the caller's Connection.
public class StaffDAO {

    private final Connection con;

    public StaffDAO(Connection con) {
        this.con = con;
    }

    // FR 1.3.1: true if this user is a staff member whose account is active.
    // Staff pages re-check this in the database instead of trusting the
    // role stored in the session, so a deactivated staff account loses access.
    public boolean isActiveStaff(int userId) throws SQLException {

        try (PreparedStatement ps = con.prepareStatement(
                "SELECT 1 FROM Staff s "
                + "  JOIN UserAccount u ON u.UserId = s.UserId "
                + " WHERE s.UserId = ? "
                + "   AND u.Role = 'STAFF' "
                + "   AND u.IsActive = 1")) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }
}
