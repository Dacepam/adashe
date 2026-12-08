public with sharing class RotationOrderController {
    public class RotationRow {
        @AuraEnabled public Id slotId;
        @AuraEnabled public String memberName;
        @AuraEnabled public Integer position;
        @AuraEnabled public Date payoutDate;
    }

    @AuraEnabled(cacheable=true)
    public static List<RotationRow> getMyRotation(Id cycleId) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        List<RotationRow> rows = new List<RotationRow>();

        for (Rotation_Slot__c slot : [
            SELECT Id, Position__c, Payout_Date__c,
                   Membership__r.Member__r.Name
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycleId
            AND Membership__r.Member__r.User__c = :UserInfo.getUserId()
            ORDER BY Position__c ASC
        ]) {
            RotationRow row = new RotationRow();
            row.slotId = slot.Id;
            row.memberName = slot.Membership__r.Member__r.Name;
            row.position = slot.Position__c == null
                ? null : slot.Position__c.intValue();
            row.payoutDate = slot.Payout_Date__c;
            rows.add(row);
        }

        return rows;
    }

    @AuraEnabled(cacheable=true)
    public static List<RotationRow> getAdminRotation(Id cycleId) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        Savings_Cycle__c cycle = [
            SELECT Id, Savings_Group__r.Admin__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
        ];

        if (cycle.Savings_Group__r.Admin__c != UserInfo.getUserId()) {
            throw new AuraHandledException(
                'You are not authorized to view this group rotation.'
            );
        }

        List<RotationRow> rows = new List<RotationRow>();

        for (Rotation_Slot__c slot : [
            SELECT Id, Position__c, Payout_Date__c,
                   Membership__r.Member__r.Name
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycleId
            ORDER BY Position__c ASC
        ]) {
            RotationRow row = new RotationRow();
            row.slotId = slot.Id;
            row.memberName = slot.Membership__r.Member__r.Name;
            row.position = slot.Position__c == null
                ? null : slot.Position__c.intValue();
            row.payoutDate = slot.Payout_Date__c;
            rows.add(row);
        }

        return rows;
    }
}
