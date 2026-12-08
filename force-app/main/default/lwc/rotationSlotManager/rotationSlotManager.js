import { LightningElement, api } from 'lwc';
import getActiveMemberships
    from '@salesforce/apex/RotationSlotController.getActiveMemberships';
import assignSlots
    from '@salesforce/apex/RotationSlotController.assignSlots';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const COLUMNS = [
    { label: 'Member', fieldName: 'memberName', type: 'text' },
    {
        label: 'Position',
        fieldName: 'position',
        type: 'number',
        editable: true
    },
    {
        label: 'Payout Date',
        fieldName: 'payoutDate',
        type: 'date-local',
        editable: true
    }
];

export default class RotationSlotManager extends LightningElement {
    @api recordId;
    columns = COLUMNS;
    rows;
    draftValues = [];
    error;

    connectedCallback() {
        this.loadRows();
    }

    async loadRows() {
        try {
            this.rows = await getActiveMemberships({ cycleId: this.recordId });
            this.error = undefined;
        } catch (e) {
            this.error = e.body?.message || 'Unable to load active memberships.';
        }
    }

    async handleSave(event) {
        const changes = new Map(
            this.rows.map(row => [row.membershipId, { ...row }])
        );

        event.detail.draftValues.forEach(change => {
            const row = changes.get(change.membershipId);
            changes.set(change.membershipId, { ...row, ...change });
        });

        const assignments = [...changes.values()].map(row => ({
            membershipId: row.membershipId,
            position: Number(row.position),
            payoutDate: row.payoutDate || null
        }));

        try {
            await assignSlots({
                cycleId: this.recordId,
                assignments
            });
            this.draftValues = [];
            this.dispatchEvent(new ShowToastEvent({
                title: 'Rotation saved',
                message: 'The rotation order has been saved.',
                variant: 'success'
            }));
            await this.loadRows();
        } catch (e) {
            this.error = e.body?.message || 'Unable to save rotation order.';
        }
    }
}
