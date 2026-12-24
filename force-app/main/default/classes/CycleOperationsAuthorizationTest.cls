@IsTest
private class CycleOperationsAuthorizationTest {
    private class ForeignGroupContext {
        User actor;
        Id cycleId;
    }

    @TestSetup
    static void setupOwnerGroup() {
        // Use a dedicated non-platform-admin user. The developer org's running user
        // may have Adashe_Platform_Admin assigned for combined admin testing.
        User ownerAdmin = makeUser('owneradmin');
        PermissionSet chairmanPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Chairman_Dashboard' LIMIT 1
        ];
        PermissionSet portalDashboardPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1
        ];
        insert new List<PermissionSetAssignment>{
            new PermissionSetAssignment(
                AssigneeId = ownerAdmin.Id,
                PermissionSetId = chairmanPermission.Id
            ),
            new PermissionSetAssignment(
                AssigneeId = ownerAdmin.Id,
                PermissionSetId = portalDashboardPermission.Id
            )
        };
        System.runAs(ownerAdmin) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Authorization Owner Group',
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 1000,
                Frequency__c = 'Monthly',
                Admin__c = ownerAdmin.Id
            );
            insert groupRecord;
            insert new Savings_Cycle__c(
                Name = 'Authorization Owner Cycle',
                Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today().addMonths(-2),
                End_Date__c = Date.today().addDays(-1),
                Status__c = 'Active'
            );
        }
    }

    private static User makeUser(String suffix) {
        Profile profileRecord = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String uniquePart = String.valueOf(DateTime.now().getTime()) + suffix;
        User actor = new User(
            Alias = ('sec' + suffix.left(5)).left(8),
            Email = 'security-' + uniquePart + '@adashe.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Authorization ' + suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = 'security-' + uniquePart + '@adashe.test'
        );
        insert actor;
        return actor;
    }

    private static ForeignGroupContext makeForeignGroup(String suffix, Boolean platformAdmin) {
        ForeignGroupContext context = new ForeignGroupContext();
        context.actor = makeUser(suffix);
        User actualGroupAdmin = platformAdmin ? makeUser(suffix + 'owner') : context.actor;

        String rolePermissionName = platformAdmin
            ? 'Adashe_Platform_Admin' : 'Adashe_Chairman_Dashboard';
        PermissionSet rolePermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = :rolePermissionName
            LIMIT 1
        ];
        PermissionSet portalDashboardPermission = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1
        ];
        insert new List<PermissionSetAssignment>{
            new PermissionSetAssignment(
                AssigneeId = context.actor.Id,
                PermissionSetId = rolePermission.Id
            ),
            new PermissionSetAssignment(
                AssigneeId = context.actor.Id,
                PermissionSetId = portalDashboardPermission.Id
            )
        };

        System.runAs(context.actor) {
            Savings_Group__c foreignGroup = new Savings_Group__c(
                Name = 'Authorization Foreign Group ' + suffix,
                Group_Type__c = 'Fixed Savings',
                Status__c = 'Active',
                Contribution_Amount__c = 1000,
                Frequency__c = 'Monthly',
                Admin__c = actualGroupAdmin.Id,
                Platform_Administrator__c = platformAdmin ? context.actor.Id : null
            );
            insert foreignGroup;
            Savings_Cycle__c foreignCycle = new Savings_Cycle__c(
                Name = 'Authorization Foreign Cycle ' + suffix,
                Savings_Group__c = foreignGroup.Id,
                Start_Date__c = Date.today().addMonths(-2),
                End_Date__c = Date.today().addDays(-1),
                Status__c = 'Active'
            );
            insert foreignCycle;
            context.cycleId = foreignCycle.Id;
        }
        return context;
    }


    private static Id createSecurityPayout(Id cycleId, String suffix) {
        Savings_Cycle__c cycle = [
            SELECT Id, Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
        ];

        Member__c payoutMember = new Member__c(
            Name = 'Authorization payout member ' + suffix
        );
        insert payoutMember;

        Membership__c payoutMembership = new Membership__c(
            Member__c = payoutMember.Id,
            Savings_Group__c = cycle.Savings_Group__c,
            Status__c = 'Active',
            Join_Date__c = Date.today()
        );
        insert payoutMembership;

        Payout__c payout = new Payout__c(
            Savings_Cycle__c = cycleId,
            Membership__c = payoutMembership.Id,
            Principal__c = 1,
            Interest__c = 0,
            Total__c = 1,
            Status__c = 'Pending',
            Payout_Key__c = String.valueOf(cycleId) + ':' + suffix
        );
        insert payout;
        return payout.Id;
    }

    @IsTest
    static void assignedPlatformAdministratorCannotPerformFinancialOperations() {
        ForeignGroupContext context =
            makeForeignGroup('financialplatform', true);
        Id payoutId;

        Integer denials = 0;
        System.runAs(context.actor) {
            payoutId = createSecurityPayout(
                context.cycleId, 'PLATFORM_FINANCIAL'
            );

            try {
                CycleCloseoutService.closeCycle(context.cycleId);
            } catch (Exception expected) {
                denials++;
            }

            try {
                PayoutSettlementService.settle(payoutId);
            } catch (Exception expected) {
                denials++;
            }
        }

        System.assertEquals(
            2,
            denials,
            'An assigned Platform Administrator may report on the group but must not close its cycle or settle its payouts.'
        );
    }

    @IsTest
    static void unassignedUserCannotPerformFinancialOperations() {
        User unassignedUser = makeUser('unassigned');
        Id cycleId = ownerCycleId();
        Id payoutId = createSecurityPayout(
            cycleId, 'UNASSIGNED_FINANCIAL'
        );

        Integer denials = 0;
        System.runAs(unassignedUser) {
            try {
                CycleCloseoutService.closeCycle(cycleId);
            } catch (Exception expected) {
                denials++;
            }

            try {
                PayoutSettlementService.settle(payoutId);
            } catch (Exception expected) {
                denials++;
            }
        }

        System.assertEquals(
            2,
            denials,
            'A user who is neither the assigned Chairman nor the assigned Platform Administrator must be denied both financial operations.'
        );
    }

    private static Id ownerCycleId() {
        return [SELECT Id FROM Savings_Cycle__c
                WHERE Name = 'Authorization Owner Cycle' LIMIT 1].Id;
    }

    @IsTest
    static void ordinaryMemberIsDeniedAdministrativeCycleActions() {
        User memberUser = makeUser('member');
        Id cycleId = ownerCycleId();
        Savings_Cycle__c cycle = [SELECT Savings_Group__c FROM Savings_Cycle__c WHERE Id = :cycleId];
        Member__c payoutMember = new Member__c(Name = 'Authorization payout member');
        insert payoutMember;
        Membership__c payoutMembership = new Membership__c(
            Member__c = payoutMember.Id, Savings_Group__c = cycle.Savings_Group__c,
            Status__c = 'Active', Join_Date__c = Date.today()
        );
        insert payoutMembership;
        Payout__c payout = new Payout__c(
            Savings_Cycle__c = cycleId, Membership__c = payoutMembership.Id,
            Principal__c = 1, Interest__c = 0, Total__c = 1,
            Status__c = 'Pending', Payout_Key__c = String.valueOf(cycleId) + ':SECURITY'
        );
        insert payout;
        Integer denials = 0;

        System.runAs(memberUser) {
            try {
                CycleOperationsController.closeCycle(cycleId);
            } catch (Exception e) {
                denials++;
            }
            try {
                CycleOperationsController.getCycleSummary(cycleId);
            } catch (Exception e) {
                denials++;
            }
            try {
                CycleCloseoutService.closeCycle(cycleId);
            } catch (Exception e) {
                denials++;
            }
            try {
                PayoutSettlementService.settle(payout.Id);
            } catch (Exception e) {
                denials++;
            }
        }
        System.assertEquals(4, denials,
            'A user who is neither the group admin nor a platform admin must be denied controller and direct service operations.');
    }

    @IsTest
    static void groupAdminIsDeniedAccessToAnotherGroupsCycle() {
        ForeignGroupContext foreignContext = makeForeignGroup('groupb', false);
        Id foreignCycleId = foreignContext.cycleId;
        Integer denials = 0;

        // Run as the dedicated owner-group admin, not the org's developer user,
        // who may hold Adashe_Platform_Admin and legitimately bypass group checks.
        User ownerAdmin = [SELECT Id FROM User WHERE Username LIKE 'security-%@adashe.test'
                           AND LastName = 'Authorization owneradmin' LIMIT 1];
        System.runAs(ownerAdmin) {
            try {
                CycleOperationsController.closeCycle(foreignCycleId);
            } catch (Exception e) {
                denials++;
            }
            try {
                CycleOperationsController.getCycleSummary(foreignCycleId);
            } catch (Exception e) {
                denials++;
            }
        }
        System.assertEquals(2, denials,
            'A group admin must not close or report on another group\'s cycle.');
    }

    @IsTest
    static void platformAdminCanReadAnotherGroupsCycleSummary() {
        ForeignGroupContext platformContext = makeForeignGroup('platform', true);
        CycleReportingService.CycleSummary summary;
        System.runAs(platformContext.actor) {
            summary = CycleOperationsController.getCycleSummary(platformContext.cycleId);
        }
        System.assertEquals(platformContext.cycleId, summary.cycleId,
            'A user with the platform-admin custom permission must retain cross-group oversight.');
    }

    @IsTest
    static void assignedChairmanCannotChangeActivatedCycleFinancialTerms() {
        User chairman = [SELECT Id FROM User WHERE LastName = 'Authorization owneradmin' LIMIT 1];
        Savings_Cycle__c cycle = [
            SELECT Id, Interest_Rate__c FROM Savings_Cycle__c
            WHERE Name = 'Authorization Owner Cycle' LIMIT 1
        ];
        cycle.Interest_Rate__c = 12;

        Boolean rejected = false;
        System.runAs(chairman) {
            try {
                update cycle;
            } catch (DmlException expected) {
                rejected = true;
            }
            System.assertEquals(cycle.Id,
                CycleOperationsController.getCycleSummary(cycle.Id).cycleId,
                'An authorized chairman operation should remain available.');
        }
        System.assertEquals(true, rejected,
            'An assigned chairman must not change locked financial terms.');
    }

}
