public with sharing class PortalDashboardController {

    public class MemberDashboard {
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer upcomingPayoutCount { get; set; }
        @AuraEnabled public Integer outstandingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalPaid { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public List<GroupRow> groups { get; set; }
        @AuraEnabled public List<CycleRow> cycles { get; set; }
        @AuraEnabled public List<RotationRow> upcomingPayouts { get; set; }
    }

    public class GroupRow {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String membershipStatus { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
    }

    public class CycleRow {
        @AuraEnabled public Id cycleId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public Date startDate { get; set; }
        @AuraEnabled public Date endDate { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String interestType { get; set; }
        @AuraEnabled public Decimal interestRate { get; set; }
    }

    public class RotationRow {
        @AuraEnabled public Id slotId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public Integer position { get; set; }
        @AuraEnabled public Date payoutDate { get; set; }
    }

    public class AdminDashboard {
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeGroupCount { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal outstandingContributionAmount { get; set; }
        @AuraEnabled public Boolean isPlatformAdmin { get; set; }
        @AuraEnabled public List<AdminGroupRow> groups { get; set; }
    }

    public class AdminGroupRow {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static MemberDashboard getMemberDashboard() {
        List<Member__c> members = [
            SELECT Id, Name
            FROM Member__c
            WHERE User__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];

        if (members.isEmpty()) {
            throw new AuraHandledException(
                'Your Salesforce user is not linked to an Adashe member record. Please contact your group administrator.'
            );
        }

        Member__c member = members[0];

        MemberDashboard result = new MemberDashboard();
        result.memberName = member.Name;
        result.groupCount = 0;
        result.activeCycleCount = 0;
        result.upcomingPayoutCount = 0;
        result.outstandingContributionCount = 0;
        result.totalDue = 0;
        result.totalPaid = 0;
        result.outstandingAmount = 0;
        result.groups = new List<GroupRow>();
        result.cycles = new List<CycleRow>();
        result.upcomingPayouts = new List<RotationRow>();

        List<Membership__c> memberships = [
            SELECT Id, Status__c, Savings_Group__c,
                   Savings_Group__r.Name,
                   Savings_Group__r.Group_Type__c,
                   Savings_Group__r.Contribution_Amount__c,
                   Savings_Group__r.Frequency__c
            FROM Membership__c
            WHERE Member__c = :member.Id
              AND Status__c = 'Active'
            WITH USER_MODE
            ORDER BY Savings_Group__r.Name
        ];

        Set<Id> membershipIds = new Set<Id>();
        Set<Id> groupIds = new Set<Id>();

        for (Membership__c membership : memberships) {
            membershipIds.add(membership.Id);
            groupIds.add(membership.Savings_Group__c);

            GroupRow row = new GroupRow();
            row.membershipId = membership.Id;
            row.groupId = membership.Savings_Group__c;
            row.groupName = membership.Savings_Group__r.Name;
            row.groupType = membership.Savings_Group__r.Group_Type__c;
            row.membershipStatus = membership.Status__c;
            row.contributionAmount = membership.Savings_Group__r.Contribution_Amount__c;
            row.frequency = membership.Savings_Group__r.Frequency__c;
            result.groups.add(row);
        }

        result.groupCount = result.groups.size();

        if (groupIds.isEmpty()) {
            return result;
        }

        List<Savings_Cycle__c> activeCycles = [
            SELECT Id, Savings_Group__c, Savings_Group__r.Name,
                   Start_Date__c, End_Date__c, Status__c,
                   Interest_Type__c, Interest_Rate__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH USER_MODE
            ORDER BY Start_Date__c DESC
        ];

        for (Savings_Cycle__c cycle : activeCycles) {
            CycleRow row = new CycleRow();
            row.cycleId = cycle.Id;
            row.groupId = cycle.Savings_Group__c;
            row.groupName = cycle.Savings_Group__r.Name;
            row.startDate = cycle.Start_Date__c;
            row.endDate = cycle.End_Date__c;
            row.status = cycle.Status__c;
            row.interestType = cycle.Interest_Type__c;
            row.interestRate = cycle.Interest_Rate__c;
            result.cycles.add(row);
        }

        result.activeCycleCount = result.cycles.size();

        if (!membershipIds.isEmpty()) {
            List<Contribution__c> memberContributions = [
                SELECT Id, Amount_Due__c, Amount_Paid__c, Status__c
                FROM Contribution__c
                WHERE Membership__c IN :membershipIds
                WITH SYSTEM_MODE
            ];
            Map<Id, Decimal> reversedAmounts =
                PortalDashboardReversalService.getReversedAmountsByContribution(memberContributions);
            for (Contribution__c contribution : memberContributions) {
                if (contribution.Status__c == 'Waived') continue;
                Decimal due = contribution.Amount_Due__c == null
                    ? 0 : contribution.Amount_Due__c;
                Decimal paid = contribution.Amount_Paid__c == null
                    ? 0 : contribution.Amount_Paid__c;
                Decimal reversed = reversedAmounts.containsKey(contribution.Id)
                    ? reversedAmounts.get(contribution.Id) : 0;
                Decimal netPaid = Math.max(paid - reversed, 0);
                Decimal outstanding = Math.max(due - netPaid, 0);

                result.totalDue += due;
                result.totalPaid += netPaid;

                if (outstanding > 0 &&
                    (contribution.Status__c == 'Pending' ||
                     contribution.Status__c == 'Late' || reversed > 0)) {
                    result.outstandingContributionCount++;
                    result.outstandingAmount += outstanding;
                }
            }

            for (Rotation_Slot__c slot : [
                SELECT Id, Position__c, Payout_Date__c,
                       Savings_Cycle__r.Savings_Group__r.Name,
                       Membership__r.Member__r.Name
                FROM Rotation_Slot__c
                WHERE Membership__c IN :membershipIds
                  AND Payout_Date__c >= TODAY
                WITH USER_MODE
                ORDER BY Payout_Date__c ASC
                LIMIT 10
            ]) {
                RotationRow row = new RotationRow();
                row.slotId = slot.Id;
                row.groupName =
                    slot.Savings_Cycle__r.Savings_Group__r.Name;
                row.memberName = slot.Membership__r.Member__r.Name;
                row.position = slot.Position__c == null
                    ? null : slot.Position__c.intValue();
                row.payoutDate = slot.Payout_Date__c;
                result.upcomingPayouts.add(row);
            }
        }

        result.upcomingPayoutCount = result.upcomingPayouts.size();
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static AdminDashboard getAdminDashboard() {
        Boolean platformAdmin =
            FeatureManagement.checkPermission('Adashe_Platform_Admin');
        Boolean chairman =
            FeatureManagement.checkPermission('Adashe_Chairman_Dashboard');
        if (!platformAdmin && !chairman) {
            throw new AuraHandledException(
                'You are not authorized to access the administrator dashboard.'
            );
        }

        List<Savings_Group__c> groupRecords;
        if (platformAdmin && chairman) {
            groupRecords = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Platform_Administrator__c = :UserInfo.getUserId()
                   OR Admin__c = :UserInfo.getUserId()
                WITH USER_MODE
                ORDER BY Name
                LIMIT 200
            ];
        } else if (platformAdmin) {
            groupRecords = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Platform_Administrator__c = :UserInfo.getUserId()
                WITH USER_MODE
                ORDER BY Name
                LIMIT 200
            ];
        } else {
            groupRecords = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Admin__c = :UserInfo.getUserId()
                WITH USER_MODE
                ORDER BY Name
                LIMIT 200
            ];
        }

        AdminDashboard result = new AdminDashboard();
        result.isPlatformAdmin = platformAdmin;
        result.groupCount = groupRecords.size();
        result.activeGroupCount = 0;
        result.memberCount = 0;
        result.activeCycleCount = 0;
        result.pendingContributionCount = 0;
        result.outstandingContributionAmount = 0;
        result.groups = new List<AdminGroupRow>();

        Set<Id> groupIds = new Set<Id>();
        Map<Id, AdminGroupRow> rowsByGroup = new Map<Id, AdminGroupRow>();

        for (Savings_Group__c groupRecord : groupRecords) {
            groupIds.add(groupRecord.Id);

            AdminGroupRow row = new AdminGroupRow();
            row.groupId = groupRecord.Id;
            row.groupName = groupRecord.Name;
            row.groupType = groupRecord.Group_Type__c;
            row.status = groupRecord.Status__c;
            row.contributionAmount = groupRecord.Contribution_Amount__c;
            row.frequency = groupRecord.Frequency__c;
            row.memberCount = 0;
            row.activeCycleCount = 0;
            row.pendingContributionCount = 0;

            if (groupRecord.Status__c == 'Active') {
                result.activeGroupCount++;
            }

            rowsByGroup.put(groupRecord.Id, row);
            result.groups.add(row);
        }

        if (groupIds.isEmpty()) {
            return result;
        }

        Map<Id, Set<Id>> memberIdsByGroup = new Map<Id, Set<Id>>();
        Set<Id> portfolioMemberIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Id, Savings_Group__c, Member__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH USER_MODE
        ]) {
            if (!memberIdsByGroup.containsKey(membership.Savings_Group__c)) {
                memberIdsByGroup.put(
                    membership.Savings_Group__c, new Set<Id>()
                );
            }
            memberIdsByGroup.get(membership.Savings_Group__c).add(
                membership.Member__c
            );
            portfolioMemberIds.add(membership.Member__c);
        }

        for (Id groupId : memberIdsByGroup.keySet()) {
            rowsByGroup.get(groupId).memberCount =
                memberIdsByGroup.get(groupId).size();
        }
        result.memberCount = portfolioMemberIds.size();

        Set<Id> cycleIds = new Set<Id>();
        Map<Id, Id> cycleToGroup = new Map<Id, Id>();

        for (Savings_Cycle__c cycle : [
            SELECT Id, Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH USER_MODE
        ]) {
            cycleIds.add(cycle.Id);
            cycleToGroup.put(cycle.Id, cycle.Savings_Group__c);
            rowsByGroup.get(cycle.Savings_Group__c).activeCycleCount++;
            result.activeCycleCount++;
        }

        if (!cycleIds.isEmpty()) {
            List<Contribution__c> activeCycleContributions = [
                SELECT Id, Savings_Cycle__c, Amount_Due__c,
                       Amount_Paid__c, Status__c
                FROM Contribution__c
                WHERE Savings_Cycle__c IN :cycleIds
                  AND Status__c != 'Waived'
                  AND (Status__c IN ('Pending', 'Late') OR Amount_Paid__c > 0)
                WITH USER_MODE
            ];
            Map<Id, Decimal> reversedAmounts =
                PortalDashboardReversalService.getReversedAmountsByContribution(activeCycleContributions);
            for (Contribution__c contribution : activeCycleContributions) {
                Decimal due = contribution.Amount_Due__c == null
                    ? 0 : contribution.Amount_Due__c;
                Decimal paid = contribution.Amount_Paid__c == null
                    ? 0 : contribution.Amount_Paid__c;
                Decimal reversed = reversedAmounts.containsKey(contribution.Id)
                    ? reversedAmounts.get(contribution.Id) : 0;
                Decimal outstanding = Math.max(due - Math.max(paid - reversed, 0), 0);
                if (outstanding <= 0 ||
                    (contribution.Status__c != 'Pending' &&
                     contribution.Status__c != 'Late' && reversed <= 0)) {
                    continue;
                }

                result.pendingContributionCount++;
                result.outstandingContributionAmount += outstanding;

                Id groupId = cycleToGroup.get(contribution.Savings_Cycle__c);
                if (groupId != null && rowsByGroup.containsKey(groupId)) {
                    rowsByGroup.get(groupId).pendingContributionCount++;
                }
            }
        }

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.Overview getChairmanOverview() {
        return ChairmanDashboardService.getOverview();
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.GroupDashboard getChairmanGroupDashboard(Id groupId) {
        return ChairmanDashboardService.getGroupDashboard(groupId);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.MemberPage getChairmanMembers(
        Id groupId, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getMembers(groupId, pageNumber, pageSize);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.ContributionPage getChairmanContributions(
        Id groupId, String status, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getContributions(groupId, status, pageNumber, pageSize);
    }

    @AuraEnabled(cacheable=true)
    public static ChairmanDashboardService.PaymentPage getChairmanPayments(
        Id groupId, Integer pageNumber, Integer pageSize
    ) {
        return ChairmanDashboardService.getPayments(groupId, pageNumber, pageSize);
    }
}
