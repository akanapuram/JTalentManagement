import { LightningElement, api } from 'lwc';

const STATUS_MAP = {
    // Application statuses
    submitted:   { label: 'Submitted',  mod: 'neutral'  },
    screening:   { label: 'Screening',  mod: 'info'     },
    interview:   { label: 'Interview',  mod: 'warning'  },
    offer:       { label: 'Offer',      mod: 'success'  },
    hired:       { label: 'Hired',      mod: 'success'  },
    withdrawn:   { label: 'Withdrawn',  mod: 'muted'    },
    rejected:    { label: 'Rejected',   mod: 'danger'   },
    // Offer statuses
    extended:    { label: 'Extended',   mod: 'info'     },
    accepted:    { label: 'Accepted',   mod: 'success'  },
    declined:    { label: 'Declined',   mod: 'danger'   },
    expired:     { label: 'Expired',    mod: 'muted'    },
    // Generic
    active:      { label: 'Active',     mod: 'success'  },
    inactive:    { label: 'Inactive',   mod: 'muted'    },
    draft:       { label: 'Draft',      mod: 'neutral'  },
    published:   { label: 'Published',  mod: 'success'  },
    'in progress': { label: 'In Progress', mod: 'info' },
    'not started': { label: 'Not Started', mod: 'neutral' },
    completed:   { label: 'Completed',  mod: 'success'  },
    approved:    { label: 'Approved',   mod: 'success'  },
    waived:      { label: 'Waived',     mod: 'muted'    },
    'pending approval': { label: 'Pending Approval', mod: 'warning' }
};

export default class TmStatusChip extends LightningElement {
    @api status = '';

    get _normalised() {
        return (this.status || '').toLowerCase().trim();
    }

    get _entry() {
        return STATUS_MAP[this._normalised] || { label: this.status, mod: 'neutral' };
    }

    get displayStatus() {
        return this._entry.label;
    }

    get chipClass() {
        return `tm-status-chip tm-status-chip--${this._entry.mod}`;
    }

    get ariaLabel() {
        return `Status: ${this._entry.label}`;
    }
}
