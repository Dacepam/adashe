@IsTest
private class GroupOnboardingAuditProtectionTest {

    @IsTest
    static void onboardingAuditRecordsCannotBeUpdatedOrDeleted() {
        PermissionSet onboardingPermissions = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Adashe_Group_Onboarding'
            LIMIT 1
        ];

        List<PermissionSetAssignment> assignments = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId()
              AND PermissionSetId = :onboardingPermissions.Id
            LIMIT 1
        ];

        if (assignments.isEmpty()) {
            insert new PermissionSetAssignment(
                AssigneeId = UserInfo.getUserId(),
                PermissionSetId = onboardingPermissions.Id
            );
        }

        Id groupId = StaffGroupOnboardingController.createGroup(
            'Audit Protection Test Group',
            'Created for audit immutability verification.',
            'Fixed Savings',
            100,
            'Weekly',
            UserInfo.getUserId()
        );

        Group_Onboarding_Audit__c auditRecord = [
            SELECT Id
            FROM Group_Onboarding_Audit__c
            WHERE CreatedById = :UserInfo.getUserId()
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
            [SELECT COUNT() FROM Group_Onboarding_Audit__c
             WHERE Id = :auditRecord.Id],
            'The original audit record must remain intact.'
        );
    }
}
