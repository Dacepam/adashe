@IsTest
private class GroupOnboardingAuditProtectionTest {

    @TestSetup
    static void createStaffUser() {
        Profile standardProfile = [
            SELECT Id
            FROM Profile
            WHERE UserType = 'Standard'
            LIMIT 1
        ];

        User staff = new User(
            Alias = 'audstaff',
            Email = 'auditstaff@example.org',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Audit Staff',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            Username = 'auditstaff' + System.currentTimeMillis() + '@example.org',
            ProfileId = standardProfile.Id
        );
        insert staff;

        PermissionSet onboardingPermissions = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Adashe_Group_Onboarding'
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = staff.Id,
            PermissionSetId = onboardingPermissions.Id
        );
    }

    @IsTest
    static void onboardingAuditRecordsCannotBeUpdatedOrDeleted() {
        User staff = [
            SELECT Id
            FROM User
            WHERE Alias = 'audstaff'
              AND LastName = 'Audit Staff'
            LIMIT 1
        ];

        Id groupId;

        System.runAs(staff) {
            groupId = StaffGroupOnboardingController.createGroup(
                'Audit Protection Test Group',
                'Created for audit immutability verification.',
                'Fixed Savings',
                100,
                'Weekly',
                staff.Id
            );
        }

        Group_Onboarding_Audit__c auditRecord = [
            SELECT Id
            FROM Group_Onboarding_Audit__c
            WHERE CreatedById = :staff.Id
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];

        Database.SaveResult updateResult = Database.update(
            new Group_Onboarding_Audit__c(Id = auditRecord.Id),
            false
        );

        System.assertEquals(
            false,
            updateResult.isSuccess(),
            'Audit records must reject updates.'
        );

        Database.DeleteResult deleteResult = Database.delete(
            auditRecord,
            false
        );

        System.assertEquals(
            false,
            deleteResult.isSuccess(),
            'Audit records must reject deletes.'
        );

        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Group_Onboarding_Audit__c
                WHERE Id = :auditRecord.Id
            ],
            'The original audit record must remain intact.'
        );
    }
}
