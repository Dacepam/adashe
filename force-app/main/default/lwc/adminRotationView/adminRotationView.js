import { LightningElement, api, wire } from 'lwc';
import getAdminRotation
    from '@salesforce/apex/RotationOrderController.getAdminRotation';

const COLUMNS = [
    { label: 'Position', fieldName: 'position', type: 'number' },
    { label: 'Member', fieldName: 'memberName' },
    { label: 'Payout Date', fieldName: 'payoutDate', type: 'date' }
];

export default class AdminRotationView extends LightningElement {
    @api recordId;
    columns = COLUMNS;
    rows;
    error;

    @wire(getAdminRotation, { cycleId: '$recordId' })
    wiredRotation({ data, error }) {
        if (data) {
            this.rows = data;
            this.error = undefined;
        } else if (error) {
            this.rows = undefined;
            this.error = error.body?.message || 'Unable to load group rotation.';
        }
    }

    get isEmpty() {
        return this.rows && this.rows.length === 0;
    }
}
