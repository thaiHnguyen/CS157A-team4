
package fittrack.model;

import java.time.LocalDate;

/**
 * Trainer model.
 *
 * Represents a Trainer record together with profile information
 * from UserAccount.
 *
 */
public class Trainer {

    private final int userId;
    private String name;
    private String email;
    private String phone;
    private LocalDate dateOfBirth;
    private String bio;
    private LocalDate hireDate;
    private Integer addedBy;

    /**
     * Existing constructor.
     * Preserved for schedule filtering and existing DAO code.
     */
    public Trainer(int userId, String name) {
        this.userId = userId;
        this.name = name;
    }

    /**
     * Constructor for a complete trainer profile.
     */
    public Trainer(int userId, String name, String email,
                   String phone, LocalDate dateOfBirth,
                   String bio, LocalDate hireDate,
                   Integer addedBy) {

        this.userId = userId;
        this.name = name;
        this.email = email;
        this.phone = phone;
        this.dateOfBirth = dateOfBirth;
        this.bio = bio;
        this.hireDate = hireDate;
        this.addedBy = addedBy;
    }

    public int getUserId() {
        return userId;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getPhone() {
        return phone;
    }

    public void setPhone(String phone) {
        this.phone = phone;
    }

    public LocalDate getDateOfBirth() {
        return dateOfBirth;
    }

    public void setDateOfBirth(LocalDate dateOfBirth) {
        this.dateOfBirth = dateOfBirth;
    }

    public String getBio() {
        return bio;
    }

    public void setBio(String bio) {
        this.bio = bio;
    }

    public LocalDate getHireDate() {
        return hireDate;
    }

    public void setHireDate(LocalDate hireDate) {
        this.hireDate = hireDate;
    }

    public Integer getAddedBy() {
        return addedBy;
    }

    public void setAddedBy(Integer addedBy) {
        this.addedBy = addedBy;
    }
}
