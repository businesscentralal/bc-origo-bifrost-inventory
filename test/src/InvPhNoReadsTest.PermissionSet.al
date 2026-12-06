namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Sustainability.Setup;
using Microsoft.Manufacturing.StandardCost;
using Microsoft.Manufacturing.Setup;
using Microsoft.Finance.Dimension;
using Microsoft.Foundation.AuditCodes;
using Microsoft.Foundation.NoSeries;
using System.Security.User;
using System.Automation;
using System.Environment.Configuration;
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

using Microsoft.Foundation.UOM;

using Microsoft.Finance.GeneralLedger.Account;

using Microsoft.Finance.VAT.Setup;

using Microsoft.Finance.Currency;

/// <summary>Test caller for #301 with placeholder no tracking reads.</summary>
permissionset 97910 "Inv Ph No Reads Test"
{
    Assignable = true;
    Caption = 'Placeholder no tracking reads', MaxLength = 30;
    Permissions =
        tabledata "Sustainability Setup" = R,
        tabledata "Reservation Entry" = r,
        tabledata "Feature Data Update Status" = r,
        tabledata "Approval Entry" = r,
        tabledata "Currency" = R,
        tabledata "VAT Posting Setup" = R,
        tabledata "Gen. Product Posting Group" = R,
        tabledata "Gen. Business Posting Group" = R,
        tabledata "G/L Account" = R,
        tabledata "Item Tracking Code" = R,
        tabledata "Default Dimension Priority" = R,
        tabledata "Reason Code" = R,
        tabledata "Source Code" = R,
        tabledata "Unit of Measure" = R,
        tabledata "Inventory Posting Group" = R,
        tabledata "Inventory Posting Setup" = R,
        tabledata "General Posting Setup" = R,
        tabledata "Dimension Buffer" = RIMD,
        tabledata "Dimension Selection Buffer" = RIMD,
        tabledata "Selected Dimension" = RIMD,
        tabledata "Dimension Translation" = R,
        tabledata Dimension = R,
        tabledata "Dimension Value" = R,
        tabledata "Default Dimension" = R,
        tabledata "Dimension Set Entry" = R,
        tabledata "Dimension Set Tree Node" = R,
        tabledata "Dimension Combination" = R,
        tabledata "Dimension Value Combination" = R,
        tabledata "Manufacturing Setup" = R,
        tabledata "User Setup" = R,
        tabledata "Source Code Setup" = R,
        tabledata "No. Series" = R,
        tabledata "No. Series Line" = RIMD,
        tabledata "Standard Cost Worksheet Name" = R,
        tabledata "Standard Cost Worksheet" = RIMD,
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
        tabledata "Item Journal Line" = RIMD;

}
