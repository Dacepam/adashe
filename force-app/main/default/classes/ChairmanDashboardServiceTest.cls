@IsTest
private class ChairmanDashboardServiceTest {
    private static User createPortalUser(String suffix) {
        Profile profileRecord = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String token = suffix + '.' + System.now().getTime() + '.' + Crypto.getRandomInteger();
        User result = new User(
            Alias = suffix.left(8), Email = token + '@adashe.test',
            EmailEncodingKey = 'UTF-8', LastName = suffix,
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos', ProfileId = profileRecord.Id,
            Username = token + '@adashe.test'
        );
        insert result;
        PermissionSet portalPermission = [
            SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = result.Id, PermissionSetId = portalPermission.Id
        );
        return result;
    }

    @TestSetup
    static void setupDashboardData() {
        User chairman = createPortalUser('chairman');
        System.runAs(chairman) {
            Savings_Group__c groupRecord = new Savings_Group__c(
                Name = 'Chairman Dashboard Group', Group_Type__c = 'Savings With Interest',
                Status__c = 'Active', Contribution_Amount__c = 5000,
                Frequency__c = 'Monthly', Admin__c = chairman.Id
            );
            insert groupRecord;
            Savings_Cycle__c cycle = new Savings_Cycle__c(
                Name = 'Chairman Dashboard Cycle', Savings_Group__c = groupRecord.Id,
                Start_Date__c = Date.today(), End_Date__c = Date.today().addMonths(1),
                Interest_Period_End__c = Date.today().addMonths(1),
                Interest_Rate__c = 10, Interest_Type__c = 'Simple', Status__c = 'Active'
            );
            insert cycle;
            Member__c memberRecord = new Member__c(Name = 'Chairman Dashboard Member');
            insert memberRecord;
            Membership__c membership = new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = groupRecord.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 10
            );
            insert membership;
            Contribution__c scheduled = [
                SELECT Id FROM Contribution__c
                WHERE Savings_Cycle__c = :cycle.Id AND Membership__c = :membership.Id
                LIMIT 1
            ];
            scheduled.Amount_Paid__c = 1000;
            scheduled.Paid_Date__c = Date.today();
            update scheduled;
        }
    }

    private static Id dashboardGroupId() {
        return [SELECT Id FROM Savings_Group__c WHERE Name = 'Chairman Dashboard Group' LIMIT 1].Id;
    }

    private static User dashboardChairman() {
        return [SELECT Id FROM User WHERE LastName = 'chairman' LIMIT 1];
    }

    private static void grantPlatformAdmin(User userRecord) {
        PermissionSet adminPermission = [
            SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Platform_Admin' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id, PermissionSetId = adminPermission.Id
        );
    }

    @IsTest
    static void assignedChairmanReceivesScopedPortfolioAndGroupSections() {
        User chairman = dashboardChairman();
        System.runAs(chairman) {
            Test.startTest();
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            ChairmanDashboardService.GroupDashboard groupDashboard =
                ChairmanDashboardService.getGroupDashboard(dashboardGroupId());
            ChairmanDashboardService.MemberPage members =
                ChairmanDashboardService.getMembers(dashboardGroupId(), 0, 25);
            ChairmanDashboardService.ContributionPage contributions =
                ChairmanDashboardService.getContributions(dashboardGroupId(), 'All', 0, 25);
            ChairmanDashboardService.PaymentPage payments =
                ChairmanDashboardService.getPayments(dashboardGroupId(), 0, 25);
            Test.stopTest();

            System.assertEquals(1, overview.groupCount);
            System.assertEquals(1, overview.memberCount);
            System.assertEquals(1, overview.activeCycleCount);
            System.assertEquals(5000, overview.totalDue);
            System.assertEquals(1000, overview.totalCollected);
            System.assertEquals(4000, overview.outstandingAmount);
            System.assertEquals(1, groupDashboard.cycles.size());
            System.assertEquals(5000, groupDashboard.financials.totalDue);
            System.assertEquals(1000, groupDashboard.financials.totalCollected);
            System.assertEquals(4000, groupDashboard.financials.outstanding);
            System.assertEquals(1, members.totalRows);
            System.assertEquals('Chairman Dashboard Member', members.rows[0].memberName);
            System.assertEquals(1, contributions.totalRows);
            System.assertEquals(4000, contributions.rows[0].outstanding);
            System.assertEquals(1, payments.totalRows);
            System.assertEquals(1000, payments.rows[0].amount);
            Decimal currentMonthCollections = 0;
            for (ChairmanDashboardService.TrendPoint point : overview.trend) {
                if (point.yearNumber == Date.today().year() &&
                    point.monthNumber == Date.today().month()) currentMonthCollections = point.collected;
            }
            System.assertEquals(1000, currentMonthCollections,
                'Trend totals must include real partial receipts recorded against pending obligations.');
        }
    }

    @IsTest
    static void unrelatedPortalUserCannotReadChairmanGroupEndpoints() {
        User unrelatedUser = createPortalUser('unrelated');
        Id groupId = dashboardGroupId();
        System.runAs(unrelatedUser) {
            Integer denials = 0;
            try { ChairmanDashboardService.getGroupDashboard(groupId); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getMembers(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getContributions(groupId, 'All', 0, 25); }
            catch (Exception error) { denials++; }
            try { ChairmanDashboardService.getPayments(groupId, 0, 25); }
            catch (Exception error) { denials++; }
            System.assertEquals(4, denials,
                'Every group detail endpoint must reject users who are not the assigned chairman.');
        }
    }

    @IsTest
    static void chairmanOverviewAggregatesAcrossGroupsWithoutCountingMembersTwice() {
        User chairman = dashboardChairman();
        Member__c memberRecord = [
            SELECT Id FROM Member__c WHERE Name = 'Chairman Dashboard Member' LIMIT 1
        ];
        System.runAs(chairman) {
            Savings_Group__c secondGroup = new Savings_Group__c(
                Name = 'Chairman Second Group', Group_Type__c = 'Fixed Savings',
                Status__c = 'Active', Contribution_Amount__c = 2500,
                Frequency__c = 'Weekly', Admin__c = chairman.Id
            );
            insert secondGroup;
            insert new Membership__c(
                Member__c = memberRecord.Id, Savings_Group__c = secondGroup.Id,
                Status__c = 'Active', Join_Date__c = Date.today(), Rate_Snapshot__c = 0
            );

            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(2, overview.groupCount);
            System.assertEquals(1, overview.memberCount,
                'The same person in two administered groups must count once in the portfolio KPI.');
        }
    }

    @IsTest
    static void chairmanWithoutGroupsGetsAnEmptyOverview() {
        User unrelatedUser = createPortalUser('nogroups');
        System.runAs(unrelatedUser) {
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(0, overview.groupCount);
            System.assertEquals(0, overview.memberCount);
            System.assertEquals(0, overview.totalCollected);
            System.assertEquals(12, overview.trend.size());
        }
    }

    @IsTest
    static void platformAdminCanReadGroupsTheyDoNotAdminister() {
        User platformUser = createPortalUser('platform');
        grantPlatformAdmin(platformUser);
        System.runAs(platformUser) {
            ChairmanDashboardService.Overview overview = ChairmanDashboardService.getOverview();
            System.assertEquals(true, overview.isPlatformAdmin);
            System.assertEquals(1, overview.groupCount);
            System.assertEquals(1,
                ChairmanDashboardService.getGroupDashboard(dashboardGroupId()).cycles.size());
        }
    }
}
