import { LightningElement, api, wire } from 'lwc';
import getMyRotation
    from '@salesforce/apex/RotationOrderController.getMyRotation';

const COLUMNS = [
    { label: 'Member', fieldName: 'memberName' },
    { label: 'Position', fieldName: 'position', type: 'number' },
    { label: 'Payout Date', fieldName: 'payoutDate', type: 'date' }
];

export default class MemberRotationView extends LightningElement {
    @api recordId;
    columns = COLUMNS;
    rows;
    error;

    @wire(getMyRotation, { cycleId: '$recordId' })
    wiredRotation({ data, error }) {
        if (data) {
            this.rows = data;
            this.error = undefined;
        } else if (error) {
            this.rows = undefined;
            this.error = error.body?.message || 'Unable to load your rotation.';
        }
    }

    get hasRows() {
        return this.rows && this.rows.length > 0;
    }

    get isEmpty() {
        return this.rows && this.rows.length === 0;
    }
}
