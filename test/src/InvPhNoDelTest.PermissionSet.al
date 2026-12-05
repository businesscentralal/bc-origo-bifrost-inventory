namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Manufacturing.StandardCost;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Setup;
using Microsoft.Inventory.Tracking;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Warehouse.Structure;
using Microsoft.Warehouse.Ledger;

/// <summary>Test caller for #301 with placeholder no journal delete.</summary>
permissionset 97908 "Inv Ph No Del Test"
{
    Assignable = true;
    Caption = 'Placeholder no journal delete', MaxLength = 30;
    Permissions =
        tabledata "Standard Cost Worksheet Name" = R,
        tabledata "Standard Cost Worksheet" = RIMD,
        tabledata "Reservation Entry" = R,
        tabledata "Item Journal Batch" = R,
        tabledata "Item Journal Template" = R,
        tabledata "Item" = RIMD,
        tabledata "Item Ledger Entry" = R,
        tabledata "Stockkeeping Unit" = RIMD,
        tabledata "Phys. Invt. Counting Period" = R,
        tabledata "Value Entry" = R,
        tabledata "Item Variant" = R,
        tabledata "Location" = R,
        tabledata "Item Unit of Measure" = R,
        tabledata "Inventory Setup" = R,
        tabledata "General Ledger Setup" = R,
        tabledata "Item Application Entry" = R,
        tabledata "Phys. Invt. Item Selection" = R,
        tabledata "Bin Content" = R,
        tabledata "Warehouse Entry" = R,
        tabledata "Item Journal Line" = RIM,
        tabledata "Tracking Specification" = R;
}
