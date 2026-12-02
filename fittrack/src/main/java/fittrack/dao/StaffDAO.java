
package fittrack.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/**
 * Database operations related to staff accounts.
 *
 * All SQL for checking staff authorization is kept
 * inside this DAO rather than in JSP files.
 *
 * Uses the caller's Connection so the authorization
 * check can participate in an existing transaction.
 *
 * Used by:
 * FR 1.3.1 - Manage Members
 * FR 1.3.2 - Manage Membership Tiers
 * FR 1.3.3 - Manage Trainers
 */
public class StaffDAO {

    private final Connection con;

    public StaffDAO(Connection con) {
        if (con == null) {
            throw new IllegalArgumentException(
                "Database connection cannot be null."
            );
        }

        this.con = con;
    }

    /**
     * Checks whether the specified user is an active
     * staff member.
     *
     * Verifies:
     * 1. The user exists in the Staff table.
     * 2. The UserAccount role is STAFF.
     * 3. The account is active.
     *
     * This prevents deactivated staff accounts from
     * accessing staff-only functionality.
     *
     * @param userId UserAccount.UserId
     * @return true if the user is active staff;
     *         false otherwise
     * @throws SQLException if the database query fails
     */
    public boolean isActiveStaff(int userId)
            throws SQLException {

        if (userId <= 0) {
            return false;
        }

        String sql =
            "SELECT 1 "
            + "FROM Staff s "
            + "INNER JOIN UserAccount u "
            + "ON u.UserId = s.UserId "
            + "WHERE s.UserId = ? "
            + "AND u.Role = 'STAFF' "
            + "AND u.IsActive = 1";

        try (PreparedStatement ps =
                con.prepareStatement(sql)) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }
}
