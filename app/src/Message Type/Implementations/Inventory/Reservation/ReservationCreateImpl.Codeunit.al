namespace Origo.Bifrost.Inventory;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Tracking;
using Microsoft.Manufacturing.Document;
using Microsoft.Inventory.Transfer;
using Microsoft.Projects.Project.Planning;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Microsoft.Service.Document;
using Origo.Bifrost;

/// <summary>
/// Inventory.Reservation.Create: reserves supply for one source document line through Reservation Management
/// bound to that line, optionally restricted by tracking or a named inventory supply entry.
/// </summary>
codeunit 10076893 "Reservation Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        ProjectSubtype: Integer;
        ProjectContractEntryNo: Integer;
        SourceTaskNo: Code[20];

    var
        SourceExpectedLbl: Label 'An existing eligible item source line and valid reservation values.', Comment = 'is-IS=Fyrirliggjandi gjaldgeng upprunalína vöru og gild frátektargildi.';
        SourceNextStepLbl: Label 'Correct the source identifiers and quantity; read the source line before retrying.', Comment = 'is-IS=Leiðréttu upprunaauðkenni og magn; lestu upprunalínuna áður en þú reynir aftur.';


    /// <summary>Checks the Reservations domain and the native reservation permissions.</summary>
    /// <returns>True when the type can run for the current user and company.</returns>
    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::Reservations, Database::"Reservation Entry", true, false));
    end;

    /// <summary>Returns the reservation entry table.</summary>
    /// <returns>The table number.</returns>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Reservation Entry");
    end;

    /// <summary>Describes the message type.</summary>
    /// <returns>The description.</returns>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Reserves supply for a source document line through Reservation Management.', Comment = 'is-IS=Tekur frá framboð fyrir línu upprunaskjals með Reservation Management. (búa til frátekningu, taka sjálfvirkt frá, taka vöru frá, upprunalína).';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns the search keywords.</summary>
    /// <returns>The keywords.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'create reservation, auto reserve, reserve item, source line', Comment = 'is-IS=búa til frátekningu, taka sjálfvirkt frá, taka vöru frá, upprunalína';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Describes how the source line is selected.</summary>
    /// <returns>The selection description.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Name the source line with sourceType, sourceSubtype, sourceNo and sourceLineNo (sales, purchase, transfer, assembly, service, production, item journal or project planning line source; a project planning line also needs sourceTaskNo).', Comment = 'is-IS=Tilgreindu upprunalínuna með sourceType, sourceSubtype, sourceNo og sourceLineNo (sölu-, innkaupa-, millifærslu-, samsetningar-, þjónustu-, framleiðslu-, vörubókar- eða verkáætlunarlínuuppruni; verkáætlunarlína þarf einnig sourceTaskNo).';
    begin
        exit(SelectionDescriptionLbl);
    end;

    /// <summary>Returns the envelope contract.</summary>
    /// <param name="Envelope">The envelope.</param>
    /// <returns>True.</returns>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('forms', Forms);
        Subject.Add('description', 'The source line is named in data (sourceType, sourceNo and sourceLineNo); subject is not read.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Returns the target contract.</summary>
    /// <param name="Target">The target.</param>
    /// <returns>True.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        SourceTargetLbl: Label 'The native source pointer: Sales Line (37), Purchase Line (39), Transfer Line (5741), Assembly Header (900), Assembly Line (901), Service Line (5902), Prod. Order Line (5406), Prod. Order Component (5407), Item Journal Line (83) or Job Planning Line (1003). Add sourceBatchName for journals, sourceProdOrderLine for production and sourceTaskNo for project planning lines. For project planning lines, sourceNo is the project number and sourceLineNo is the planning line number. For production lines and assembly headers, sourceLineNo is 0.', Comment = 'is-IS=Upprunatilvísunin: sölulína (37), innkaupalína (39), millifærslulína (5741), samsetningarhaus (900), samsetningarlína (901), þjónustulína (5902), framleiðslupöntunarlína (5406), framleiðsluíhlutur (5407), vörubókarlína (83) eða verkáætlunarlína (1003). Bættu við sourceBatchName fyrir bókarlínur, sourceProdOrderLine fyrir framleiðslu og sourceTaskNo fyrir verkáætlunarlínur. Fyrir verkáætlunarlínur er sourceNo verkefnisnúmerið og sourceLineNo línunúmer verkáætlunarlínunnar. Fyrir framleiðslulínur og samsetningarhausa er sourceLineNo 0.';
    begin
        Target.Add(ContractMgt.TargetEntry('data.sourceType + data.sourceSubtype + data.sourceNo + data.sourceLineNo', 'table no., subtype, document no. and line no.', SourceTargetLbl));
        exit(true);
    end;

    /// <summary>Returns the request parameters.</summary>
    /// <param name="Parameters">The parameters.</param>
    /// <returns>True.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        SourceTypeLbl: Label 'Source table number: 37 Sales Line, 39 Purchase Line, 5741 Transfer Line, 900 Assembly Header, 901 Assembly Line, 5902 Service Line, 5406 Prod. Order Line, 5407 Prod. Order Component, 83 Item Journal Line, 1003 Job Planning Line (project planning line).', Comment = 'is-IS=Númer upprunatöflu: 37 sölulína, 39 innkaupalína, 5741 millifærslulína, 900 samsetningarhaus, 901 samsetningarlína, 5902 þjónustulína, 5406 framleiðslupöntunarlína, 5407 framleiðsluíhlutur, 83 vörubókarlína, 1003 verkáætlunarlína.';
        SourceTaskNoLbl: Label 'Required for a project planning line (sourceType 1003): the project task number. sourceNo is the project number and sourceLineNo the planning line number.', Comment = 'is-IS=Nauðsynlegt fyrir verkáætlunarlínu (sourceType 1003): verkþáttarnúmer. sourceNo er verkefnisnúmerið og sourceLineNo línunúmer verkáætlunarlínunnar.';
        SourceSubtypeLbl: Label 'Source subtype: document type ordinal (default 1 = Order for sales, purchase, assembly and service), or transfer direction (default 0 outbound, 1 inbound). Required for production (status ordinal) and item journals (entry type ordinal). For an item journal line (sourceType 83) only 4 (Transfer) can be reserved.', Locked = true;
        SourceNoLbl: Label 'Source document number, or journal template name (at most 10 characters) for an item journal source.', Comment = 'is-IS=Númer upprunaskjals eða bókarsniðmát (að hámarki 10 stafir) fyrir vörubókaruppruna.';
        SourceLineNoLbl: Label 'Native Source Ref. No.; use 0 for a production order line or assembly header.', Comment = 'is-IS=Source Ref. No.; notaðu 0 fyrir framleiðslupöntunarlínu eða samsetningarhaus.';
        QuantityLbl: Label 'Quantity to reserve, in the source line unit of measure. Greater than 0.', Comment = 'is-IS=Magn til frátekningar, í mælieiningu upprunalínunnar. Stærra en 0.';
        ItemNoLbl: Label 'Optional item number; must match the source line when sent.', Comment = 'is-IS=Valfrjálst vörunúmer; verður að passa við upprunalínuna ef það er sent.';
        LotNoLbl: Label 'Optional lot number. Only matching supply is reserved.', Comment = 'is-IS=Valfrjálst lotunúmer. Aðeins samsvarandi framboð er tekið frá.';
        SerialNoLbl: Label 'Optional serial number. Only matching supply is reserved.', Comment = 'is-IS=Valfrjálst raðnúmer. Aðeins samsvarandi framboð er tekið frá.';
        PackageNoLbl: Label 'Optional package number. Only matching supply is reserved.', Comment = 'is-IS=Valfrjálst pakkanúmer. Aðeins samsvarandi framboð er tekið frá.';
        BatchNameLbl: Label 'Required for item journal sources: journal batch; sourceNo is the journal template.', Comment = 'is-IS=Nauðsynlegt fyrir vörubókaruppruna: bókarkeyrsla; sourceNo er bókarsniðmátið.';
        ProdLineLbl: Label 'Required for production sources: parent production order line number. sourceLineNo is 0 for a production order line, or the component line number.', Comment = 'is-IS=Nauðsynlegt fyrir framleiðsluuppruna: línunúmer framleiðslupöntunar. sourceLineNo er 0 fyrir framleiðslupöntunarlínu eða línunúmer íhlutar.';
        SupplyEntryLbl: Label 'Optional positive, open Item Ledger Entry number. Reserves only this matching inventory entry; insufficient quantity refuses the whole request.', Comment = 'is-IS=Valfrjálst númer jákvæðrar opinnar vörufærslu. Tekur aðeins þessa samsvarandi birgðafærslu frá; ónógt magn hafnar allri beiðninni.';
        LocationCodeLbl: Label 'Optional location code; must match the source line location when sent.', Comment = 'is-IS=Valfrjáls staðsetningarkóði; verður að passa við staðsetningu upprunalínunnar ef hann er sendur.';
    begin
        Parameters.Add(ContractMgt.Parameter('sourceType', 'integer', true, SourceTypeLbl));
        Parameters.Add(ContractMgt.Parameter('sourceSubtype', 'integer', false, SourceSubtypeLbl));
        Parameters.Add(ContractMgt.Parameter('sourceNo', 'string', true, SourceNoLbl));
        Parameters.Add(ContractMgt.Parameter('sourceLineNo', 'integer', true, SourceLineNoLbl));
        Parameters.Add(ContractMgt.Parameter('sourceTaskNo', 'string', false, SourceTaskNoLbl));
        Parameters.Add(ContractMgt.Parameter('sourceBatchName', 'string', false, BatchNameLbl));
        Parameters.Add(ContractMgt.Parameter('sourceProdOrderLine', 'integer', false, ProdLineLbl));
        Parameters.Add(ContractMgt.Parameter('quantity', 'number', true, QuantityLbl));
        Parameters.Add(ContractMgt.Parameter('itemNo', 'string', false, ItemNoLbl));
        Parameters.Add(ContractMgt.Parameter('locationCode', 'string', false, LocationCodeLbl));
        Parameters.Add(ContractMgt.Parameter('lotNo', 'string', false, LotNoLbl));
        Parameters.Add(ContractMgt.Parameter('serialNo', 'string', false, SerialNoLbl));
        Parameters.Add(ContractMgt.Parameter('packageNo', 'string', false, PackageNoLbl));
        Parameters.Add(ContractMgt.Parameter('itemLedgerEntryNo', 'integer', false, SupplyEntryLbl));
        exit(true);
    end;

    /// <summary>Returns the response contract.</summary>
    /// <param name="Response">The response.</param>
    /// <returns>True.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        SourceTaskResponseLbl: Label 'The project task number for a project planning line (sourceType 1003); omitted for other sources.', Comment = 'is-IS=Verkþáttarnúmer fyrir verkáætlunarlínu (sourceType 1003); sleppt fyrir aðra uppruna.';
        Fields: JsonArray;
        StatusLbl: Label 'Success when at least one reservation entry was created.', Comment = 'is-IS=Success þegar a.m.k. ein frátekningarfærsla var búin til.';
        EntryNoLbl: Label 'First created reservation entry number. Pass it to Inventory.Reservation.Cancel.', Comment = 'is-IS=Númer fyrstu frátekningarfærslunnar sem var búin til. Sendu það í Inventory.Reservation.Cancel.';
        EntryNosLbl: Label 'All created reservation entry numbers (one per reserved supply).', Comment = 'is-IS=Öll númer frátekningarfærslna sem voru búnar til (eitt fyrir hvert frátekið framboð).';
        QuantityLbl: Label 'Quantity reserved by this call, in the source line unit of measure.', Comment = 'is-IS=Magn sem þetta kall tók frá, í mælieiningu upprunalínunnar.';
        FullLbl: Label 'True when the full requested quantity was reserved.', Comment = 'is-IS=True þegar allt umbeðið magn var tekið frá.';
    begin
        Response.Add('contentType', 'text/json');
        Fields.Add(ContractMgt.ResponseField('status', 'string', StatusLbl));
        Fields.Add(ContractMgt.ResponseField('entryNo', 'integer', EntryNoLbl));
        Fields.Add(ContractMgt.ResponseField('entryNos', 'array', EntryNosLbl));
        Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Item number of the source line.'));
        Fields.Add(ContractMgt.ResponseField('locationCode', 'string', 'Location code of the source line; blank when the line has none.'));
        Fields.Add(ContractMgt.ResponseField('quantity', 'decimal', QuantityLbl));
        Fields.Add(ContractMgt.ResponseField('requestedQuantity', 'decimal', 'The quantity that was asked for, as sent.'));
        Fields.Add(ContractMgt.ResponseField('fullAutoReservation', 'boolean', FullLbl));
        Fields.Add(ContractMgt.ResponseField('sourceType', 'integer', 'The source table number, as sent.'));
        Fields.Add(ContractMgt.ResponseField('sourceSubtype', 'integer', 'The source subtype that was used, including the default.'));
        Fields.Add(ContractMgt.ResponseField('sourceNo', 'string', 'The source document number, in upper case.'));
        Fields.Add(ContractMgt.ResponseField('sourceLineNo', 'integer', 'The native Source Ref. No., as sent.'));
        Fields.Add(ContractMgt.ResponseField('sourceTaskNo', 'string', SourceTaskResponseLbl));
        Fields.Add(ContractMgt.ResponseField('sourceBatchName', 'string', 'The journal batch, or blank.'));
        Fields.Add(ContractMgt.ResponseField('sourceProdOrderLine', 'integer', 'The parent production order line, or zero.'));
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Returns the error contract.</summary>
    /// <param name="Errors">The errors.</param>
    /// <returns>True.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ContractParts: Codeunit "Inventory Contract Parts ori";
        MissingWhenLbl: Label 'sourceType, sourceNo, sourceLineNo or quantity is missing.', Comment = 'is-IS=sourceType, sourceNo, sourceLineNo eða quantity vantar.';
        MissingFixLbl: Label 'Name the source table, document, line and the quantity to reserve.', Comment = 'is-IS=Tilgreindu upprunatöflu, skjal, línu og magn til frátekningar.';
        NotFoundWhenLbl: Label 'The source line does not exist.', Comment = 'is-IS=Upprunalínan er ekki til.';
        NotFoundFixLbl: Label 'Check sourceType, sourceSubtype, sourceNo and sourceLineNo.', Comment = 'is-IS=Athugaðu sourceType, sourceSubtype, sourceNo og sourceLineNo.';
        InvalidWhenLbl: Label 'Unsupported sourceType or sourceSubtype, quantity not above 0, or itemNo/locationCode differ from the source line.', Comment = 'is-IS=Óstudd sourceType eða sourceSubtype, quantity ekki yfir 0, eða itemNo/locationCode stemma ekki við upprunalínuna.';
        InvalidFixLbl: Label 'Correct the indicated parameter.', Comment = 'is-IS=Leiðréttu viðkomandi færibreytu.';
        NothingWhenLbl: Label 'No supply is available, so nothing was reserved.', Comment = 'is-IS=Ekkert framboð er tiltækt svo ekkert var tekið frá.';
        NothingFixLbl: Label 'Check inventory or incoming supply at the source location, then retry.', Comment = 'is-IS=Athugaðu birgðir eða væntanlegt framboð á staðsetningunni og reyndu aftur.';
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MultipleErrors, 'Several source identifiers or values are missing or invalid.', 'Correct every errors[] entry before retrying; nothing is reserved.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingWhenLbl, MissingFixLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'sourceType, sourceSubtype or sourceLineNo is not a whole number of 0 or more, quantity is not a number, or sourceNo, itemNo or locationCode is not text within 20, 20 and 10 characters (sourceNo must not be blank).', 'Send the integers as JSON numbers and the codes as JSON strings within their length.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, NotFoundWhenLbl, NotFoundFixLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, InvalidWhenLbl, InvalidFixLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The item journal line (sourceType 83) has another entry type than Transfer. Only 4 (Transfer) can be reserved, whatever sourceSubtype is sent.', 'Name an item journal line with entry type Transfer and send sourceSubtype 4. The line that was named cannot be reserved.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The source line is not an item line.', 'Reserve for an item line.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, NothingWhenLbl, NothingFixLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot change reservation entries.', 'Assign the Bifrost "Full Access" permission set (extended by Inventory write permissions) and a Business Central permission set that can change reservation entries.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'The native reservation error text.', 'Business Central refuses the reservation while it runs; the answer carries its text.', 'Read the error text and correct the source line or the supply it names.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The sales source item or line cannot be reserved: non-inventory item, Reserve Never, drop shipment, special order or missing shipment date.', 'Follow nextStep: choose another line, enter a shipment date, or change the Reserve setting.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The sales source line is closed: its outstanding quantity is 0.', 'Reserve for a line that still has an outstanding quantity.'));
        ContractParts.AddUnknownParameterError(Errors);
        exit(true);
    end;

    /// <summary>Returns the effect contract.</summary>
    /// <param name="Effect">The effect.</param>
    /// <returns>True.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        Preconditions.Add('The source line exists and is an item line that has supply to reserve from.');
        Effect.Add('effect', 'write');
        Effect.Add('changes', 'Creates reservation entries that tie the source line to available supply, and commits them when the call finishes. Nothing is posted; the source documents and the ledger entries stay as they are.');
        Effect.Add('idempotent', false);
        Effect.Add('permissionSet', 'BIFROST Full ori');
        Effect.Add('preconditions', Preconditions);
        Effect.Add('writes', true);
        Effect.Add('posts', false);
        exit(true);
    end;

    /// <summary>No metering override.</summary>
    /// <param name="Metering">The metering.</param>
    /// <returns>False.</returns>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Returns the related message types.</summary>
    /// <param name="Related">The related types.</param>
    /// <returns>True.</returns>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(ContractMgt.RelatedEntry('Inventory.Reservation.Get', 'Read reservations before creating one.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.Reservation.Cancel', 'Cancel a reservation instead of creating one.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.Reservation.AutoReserve', 'Reserve the whole outstanding quantity of a sales order line without naming a quantity; it reserves all or nothing.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.OrderTracking.Get', 'Read which supply is tracked against the source line after reserving.'));
        exit(true);
    end;

    /// <summary>No workflow.</summary>
    /// <param name="Workflow">The workflow.</param>
    /// <returns>False.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reservation.Get', 'Read the reservations that already exist before reserving.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reservation.Create', 'Reserve supply for the source line and keep entryNo from the answer.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.OrderTracking.Get', 'Read which supply is now tracked against the line.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reservation.Cancel', 'Cancel a reservation by its entryNo when it is no longer wanted.'));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Returns a request example.</summary>
    /// <param name="Examples">The examples.</param>
    /// <returns>True.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(ContractMgt.Example(
            'Reserve 5 units for sales order line 10000. Replace the identifiers with your own.',
            '{"type":"Inventory.Reservation.Create","data":{"sourceType":37,"sourceSubtype":1,"sourceNo":"S-ORD101001","sourceLineNo":10000,"quantity":5}}',
            '{"status":"Success","entryNo":120,"entryNos":[120],"itemNo":"1000","locationCode":"BLUE","quantity":5,"requestedQuantity":5,"fullAutoReservation":true,"sourceType":37,"sourceSubtype":1,"sourceNo":"S-ORD101001","sourceLineNo":10000}'));
        exit(true);
    end;

    /// <summary>Returns the overview.</summary>
    /// <param name="Overview">The overview.</param>
    /// <returns>True.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Reserves supply for one real source line with the same automatic reservation as the Auto Reserve action and returns the reservation entry numbers.', Comment = 'is-IS=Tekur frá framboð fyrir eina raunverulega upprunalínu með sömu sjálfvirku frátekningu og aðgerðin Taka sjálfvirkt frá og skilar númerum frátekningarfærslnanna.';
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Returns the notes.</summary>
    /// <param name="Notes">The notes.</param>
    /// <returns>True.</returns>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Sales source lines use the same item/line eligibility as AutoReserve: inventory items only, neither item nor line Reserve set to Never, no drop shipment or special order, and a shipment date is required. lotNo, serialNo and packageNo restrict the supply. itemLedgerEntryNo selects one positive, open inventory entry matching the source item, variant, location and tracking; insufficient supply refuses the whole request. Without itemLedgerEntryNo, Auto Reserve picks the supply, as the Auto Reserve action does, and reserves at most the requested quantity. A partial reservation still answers Success with fullAutoReservation false; when nothing is available the answer is PreconditionFailed and nothing is written. quantity is in the unit of measure of the source line. sourceNo, itemNo and locationCode are converted to upper case; itemNo and locationCode only check the source line. sourceSubtype defaults to 1 (Order) for sales, purchase, assembly and service and to 0 (outbound) for a transfer line. Production requires an explicit status and sourceProdOrderLine; use sourceLineNo 0 for a production order line and the component line number for a component. Item journals require an explicit entry type and sourceBatchName; sourceNo is the template. Assembly headers use sourceLineNo 0. Bifrost commits the reservation when the call finishes; under Omit Commit the caller''s transaction commits instead. Read reservations with Inventory.Reservation.Get and cancel an entry with Inventory.Reservation.Cancel.', Comment = 'is-IS=Söluupprunalínur fylgja sömu reglum um frátekningu og AutoReserve: aðeins birgðavörur, hvorki vara né lína með frátekningu Aldrei, engin bein afhending eða sérpöntun og afhendingardagur er nauðsynlegur. lotNo, serialNo og packageNo takmarka framboðið. itemLedgerEntryNo velur eina jákvæða opna birgðafærslu sem samsvarar vöru, afbrigði, staðsetningu og rakningu uppruna; ónógt framboð hafnar allri beiðninni. Án itemLedgerEntryNo velur sjálfvirk frátekning framboðið, eins og aðgerðin Taka sjálfvirkt frá, og tekur að hámarki frá umbeðið magn. Hlutafrátekning svarar samt Success með fullAutoReservation false; þegar ekkert framboð er tiltækt er svarið PreconditionFailed og ekkert er skrifað. quantity er í mælieiningu upprunalínunnar. sourceNo, itemNo og locationCode eru umbreytt í hástafi; itemNo og locationCode athuga aðeins upprunalínuna. sourceSubtype er sjálfgefið 1 (pöntun) fyrir sölu, innkaup, samsetningu og þjónustu og 0 (út) fyrir millifærslulínu. Framleiðsla krefst skýrrar stöðu og sourceProdOrderLine; notaðu sourceLineNo 0 fyrir framleiðslupöntunarlínu og línunúmer íhlutar fyrir íhlut. Vörubækur krefjast skýrrar færslutegundar og sourceBatchName; sourceNo er sniðmátið. Samsetningarhausar nota sourceLineNo 0. Bifrost vistar frátekninguna þegar kallinu lýkur; með Omit Commit vistar kallandinn færsluna í staðinn. Lestu frátekningar með Inventory.Reservation.Get og afturkallaðu færslu með Inventory.Reservation.Cancel.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Reservation requests use inbound dispatch.</summary>
    /// <returns>Inbound.</returns>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    /// <summary>Validates the source line and reserves through the isolated write process.</summary>
    /// <param name="Argument">The message argument.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ReservationEntry: Record "Reservation Entry";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        Reader: Codeunit "Request Value Reader ori";
        Process: Codeunit "Inventory Write Process ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        EntryNos: JsonArray;
        EntryNoToken: JsonToken;
        ItemNo: Text;
        LocationCode: Text;
        SourceNoText: Text;
        SourceBatchName: Text;
        SourceProdOrderLine: Integer;
        LotNo: Text;
        SerialNo: Text;
        PackageNo: Text;
        SupplyEntryNo: Integer;
        Description: Text[100];
        ReadOk: Boolean;
        Quantity: Decimal;
        QtyPerUOM: Decimal;
        ReservedQuantity: Decimal;
        ReservedQuantityBase: Decimal;
        SourceType: Integer;
        SourceSubtype: Integer;
        SourceLineNo: Integer;
        SourceRefNo: Integer;
        SourceTaskText: Text;
        SourceNoMaxLength: Integer;
        LastEntryNo: Integer;
        AvailabilityDate: Date;
        QuantityPositiveErr: Label 'quantity must be greater than zero.', Comment = 'is-IS=quantity verður að vera stærra en núll.';
        QuantityExpectedTok: Label 'a quantity greater than 0', Comment = 'is-IS=magn stærra en 0';
        SourcePointerErr: Label 'sourceLineNo must be 0 for a production order line or assembly header.', Comment = 'is-IS=sourceLineNo verður að vera 0 fyrir framleiðslupöntunarlínu eða samsetningarhaus.';
        SerialQuantityErr: Label 'A serial number reservation must request exactly one base unit.', Comment = 'is-IS=Frátekning raðnúmers verður að biðja um nákvæmlega eina grunneiningu.';
        NothingReservedErr: Label 'No reservation entry was created for the source line. No supply is available to reserve.', Comment = 'is-IS=Engin frátekningarfærsla var búin til fyrir upprunalínuna. Ekkert framboð er tiltækt til frátekningar.';
        NothingReservedExpectedTok: Label 'available supply for the source line', Comment = 'is-IS=tiltækt framboð fyrir upprunalínuna';
        NothingReservedNextStepTok: Label 'Check inventory at the source location, then retry Inventory.Reservation.Create.', Comment = 'is-IS=Athugaðu birgðir á staðsetningu upprunalínunnar og reyndu svo Inventory.Reservation.Create aftur.';
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::Reservations, Database::"Reservation Entry", true, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();
        ReadOk := ReadInteger(Argument, RequestJson, 'sourceType', true, SourceType);
        SourceSubtype := DefaultSourceSubtype(SourceType);
        if not ReadInteger(Argument, RequestJson, 'sourceSubtype', SourceType in [Database::"Prod. Order Line", Database::"Prod. Order Component", Database::"Item Journal Line"], SourceSubtype) then
            ReadOk := false;
        SourceNoMaxLength := 20;
        if SourceType = Database::"Item Journal Line" then
            SourceNoMaxLength := 10;
        if not ReadCode(Argument, RequestJson, 'sourceNo', true, SourceNoMaxLength, SourceNoText) then
            ReadOk := false;
        if not ReadInteger(Argument, RequestJson, 'sourceLineNo', true, SourceLineNo) then
            ReadOk := false;
        if not RequestJson.Contains('quantity') then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, QuantityPositiveErr, 'quantity', '<missing>', QuantityExpectedTok, SourceNextStepLbl);
            ReadOk := false;
        end else
        if not Reader.TryReadDecimal(Argument, RequestJson, 'quantity', true, Quantity) then
            ReadOk := false
        else
            if Quantity <= 0 then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, QuantityPositiveErr, 'quantity', Format(Quantity, 0, 9), QuantityExpectedTok, SourceNextStepLbl);
        if not ReadCode(Argument, RequestJson, 'itemNo', false, 20, ItemNo) then
            ReadOk := false;
        if not ReadCode(Argument, RequestJson, 'locationCode', false, 10, LocationCode) then
            ReadOk := false;
        if not ReadCode(Argument, RequestJson, 'sourceTaskNo', SourceType = Database::"Job Planning Line", 20, SourceTaskText) then
            ReadOk := false;
        SourceTaskNo := CopyStr(SourceTaskText, 1, MaxStrLen(SourceTaskNo));
        if not ReadCode(Argument, RequestJson, 'sourceBatchName', SourceType = Database::"Item Journal Line", 10, SourceBatchName) then
            ReadOk := false;
        if not ReadInteger(Argument, RequestJson, 'sourceProdOrderLine', SourceType in [Database::"Prod. Order Line", Database::"Prod. Order Component"], SourceProdOrderLine) then
            ReadOk := false;
        if not ReadCode(Argument, RequestJson, 'lotNo', false, 50, LotNo) then
            ReadOk := false;
        if not ReadCode(Argument, RequestJson, 'serialNo', false, 50, SerialNo) then
            ReadOk := false;
        if not ReadCode(Argument, RequestJson, 'packageNo', false, 50, PackageNo) then
            ReadOk := false;
        if not ReadInteger(Argument, RequestJson, 'itemLedgerEntryNo', false, SupplyEntryNo) then
            ReadOk := false;
        if Parts.RespondToProblems(Argument) or not ReadOk then
            exit;
        if (SourceType in [Database::"Prod. Order Line", Database::"Assembly Header"]) and (SourceLineNo <> 0) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, SourcePointerErr, 'sourceLineNo', Format(SourceLineNo, 0, 9), '0', SourceNextStepLbl);
            exit;
        end;
        if not ReadSourceLine(Argument, SourceType, SourceSubtype, CopyStr(SourceNoText, 1, 20), SourceLineNo, CopyStr(SourceBatchName, 1, 10), SourceProdOrderLine, ItemNo, LocationCode, AvailabilityDate, QtyPerUOM, Description) then
            exit;
        SourceRefNo := SourceLineNo;
        if SourceType = Database::"Job Planning Line" then begin
            // Project planning lines are reserved under their status and job contract entry number.
            SourceSubtype := ProjectSubtype;
            SourceRefNo := ProjectContractEntryNo;
        end;
        if (SerialNo <> '') and (Round(Quantity * QtyPerUOM, 0.00001) <> 1) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, SerialQuantityErr, 'quantity', Format(Quantity, 0, 9), QuantityExpectedTok, SourceNextStepLbl);
            exit;
        end;
        if AvailabilityDate = 0D then
            AvailabilityDate := WorkDate();

        ReservationEntry.ReadIsolation := IsolationLevel::ReadCommitted;
        ReservationEntry.SetLoadFields("Entry No.");
        if ReservationEntry.FindLast() then
            LastEntryNo := ReservationEntry."Entry No.";
        Process.SetOperation('ReservationCreate');
        Process.SetReservation(SourceType, SourceSubtype, CopyStr(SourceNoText, 1, 20), SourceRefNo, Quantity, Round(Quantity * QtyPerUOM, 0.00001), AvailabilityDate, Description);
        Process.SetReservationSourceDetails(CopyStr(SourceBatchName, 1, 10), SourceProdOrderLine);
        Process.SetReservationSupply(SupplyEntryNo, CopyStr(LotNo, 1, 50), CopyStr(SerialNo, 1, 50), CopyStr(PackageNo, 1, 50));
        if Argument."Omit Commit" then
            Process.Run(Argument)
        else
            if not Process.Run(Argument) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, GetLastErrorText(), 'sourceNo', SourceNoText, SourceExpectedLbl, SourceNextStepLbl);
                exit;
            end;

        // Native reservation can replace the last tracking entry read above. Discard its partial record buffer.
        Clear(ReservationEntry);
        ReservationEntry.SetFilter("Entry No.", '>%1', LastEntryNo);
        ReservationEntry.SetRange("Source Type", SourceType);
        ReservationEntry.SetRange("Source Subtype", SourceSubtype);
        ReservationEntry.SetRange("Source ID", CopyStr(SourceNoText, 1, 20));
        ReservationEntry.SetRange("Source Ref. No.", SourceRefNo);
        if SourceType = Database::"Item Journal Line" then
            ReservationEntry.SetRange("Source Batch Name", CopyStr(SourceBatchName, 1, 10));
        if SourceType in [Database::"Prod. Order Line", Database::"Prod. Order Component"] then
            ReservationEntry.SetRange("Source Prod. Order Line", SourceProdOrderLine);
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        ReservationEntry.SetLoadFields("Entry No.", Quantity, "Quantity (Base)");
        if ReservationEntry.FindSet() then
            repeat
                EntryNos.Add(ReservationEntry."Entry No.");
                ReservedQuantity += Abs(ReservationEntry.Quantity);
                ReservedQuantityBase += Abs(ReservationEntry."Quantity (Base)");
            until ReservationEntry.Next() = 0;
        if EntryNos.Count() = 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NothingReservedErr, 'quantity', Format(Quantity, 0, 9), NothingReservedExpectedTok, NothingReservedNextStepTok);
            exit;
        end;

        EntryNos.Get(0, EntryNoToken);
        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('entryNo', EntryNoToken.AsValue().AsInteger());
        ResponseJson.Add('entryNos', EntryNos);
        ResponseJson.Add('itemNo', ItemNo);
        ResponseJson.Add('locationCode', LocationCode);
        ResponseJson.Add('quantity', ReservedQuantity);
        ResponseJson.Add('requestedQuantity', Quantity);
        // Native AutoReserve caps the request at the open quantity of the line and still reports it as full.
        ResponseJson.Add('fullAutoReservation', ReservedQuantityBase >= Round(Quantity * QtyPerUOM, 0.00001));
        ResponseJson.Add('sourceType', SourceType);
        ResponseJson.Add('sourceSubtype', SourceSubtype);
        ResponseJson.Add('sourceNo', SourceNoText);
        ResponseJson.Add('sourceLineNo', SourceLineNo);
        if SourceType = Database::"Job Planning Line" then
            ResponseJson.Add('sourceTaskNo', SourceTaskNo);
        ResponseJson.Add('sourceBatchName', SourceBatchName);
        ResponseJson.Add('sourceProdOrderLine', SourceProdOrderLine);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure DefaultSourceSubtype(SourceType: Integer): Integer
    begin
        // Sales, purchase and assembly default to Order; a transfer line defaults to the outbound side.
        if SourceType in [Database::"Sales Line", Database::"Purchase Line", Database::"Assembly Line", Database::"Assembly Header", Database::"Service Line"] then
            exit(1);
        exit(0);
    end;

    local procedure ReadSourceLine(var Argument: Record "Message Argument ori"; SourceType: Integer; SourceSubtype: Integer; SourceNo: Code[20]; SourceLineNo: Integer; SourceBatchName: Code[10]; SourceProdOrderLine: Integer; var ItemNo: Text; var LocationCode: Text; var AvailabilityDate: Date; var QtyPerUOM: Decimal; var Description: Text[100]): Boolean
    var
        SalesLine: Record "Sales Line";
        ServiceLine: Record "Service Line";
        ProdOrderLine: Record "Prod. Order Line";
        ProdOrderComponent: Record "Prod. Order Component";
        ItemJournalLine: Record "Item Journal Line";
        AssemblyHeader: Record "Assembly Header";
        PurchaseLine: Record "Purchase Line";
        TransferLine: Record "Transfer Line";
        AssemblyLine: Record "Assembly Line";
        ReservationPolicy: Codeunit "Reserv. AutoReserve Proc ori";
        SourceItemNo: Code[20];
        SourceLocationCode: Code[10];
        Found: Boolean;
        UnsupportedSourceErr: Label 'sourceType %1 is not a supported reservation source. Use 37, 39, 5741, 900, 901, 5902, 5406, 5407, 83 or 1003.', Comment = '%1 = source table number; is-IS=sourceType %1 er ekki studdur frátekningaruppruni. Notaðu 37, 39, 5741, 900, 901, 5902, 5406, 5407, 83 eða 1003.';
        UnsupportedSourceExpectedTok: Label '37, 39, 5741, 900, 901, 5902, 5406, 5407, 83 or 1003', Locked = true;
        SubtypeErr: Label 'sourceSubtype %1 is not valid for sourceType %2.', Comment = '%1 = subtype; %2 = source table number; is-IS=sourceSubtype %1 á ekki við sourceType %2.';
        SourceNotFoundErr: Label 'Source line %1 %2 %3 was not found.', Comment = '%1 = source table number; %2 = document number; %3 = line number; is-IS=Upprunalína %1 %2 %3 fannst ekki.';
        NotItemErr: Label 'Source line %1 %2 %3 is not an item line.', Comment = '%1 = source table number; %2 = document number; %3 = line number; is-IS=Upprunalína %1 %2 %3 er ekki vörulína.';
        ItemMismatchErr: Label 'itemNo %1 does not match the source line item %2.', Comment = '%1 = requested item; %2 = source item; is-IS=itemNo %1 passar ekki við vöru upprunalínunnar %2.';
        ClosedLineErr: Label 'Sales line %1 %2 is closed: its outstanding quantity is 0, so nothing can be reserved for it.', Comment = '%1 = document number; %2 = line number; is-IS=Sölulína %1 %2 er lokuð: útistandandi magn hennar er 0 svo ekkert er hægt að taka frá fyrir hana.';
        LocationMismatchErr: Label 'locationCode %1 does not match the source line location %2.', Comment = '%1 = requested location; %2 = source location; is-IS=locationCode %1 passar ekki við staðsetningu upprunalínunnar %2.';
    begin
        QtyPerUOM := 1;
        case SourceType of
            Database::"Service Line":
                begin
                    if not Enum::"Service Document Type".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    Found := ServiceLine.Get(Enum::"Service Document Type".FromInteger(SourceSubtype), SourceNo, SourceLineNo);
                    if Found then begin
                        if ServiceLine.Type <> ServiceLine.Type::Item then
                            exit(RespondNotItem(Argument, NotItemErr, SourceType, SourceNo, SourceLineNo));
                        SourceItemNo := ServiceLine."No.";
                        SourceLocationCode := ServiceLine."Location Code";
                        QtyPerUOM := ServiceLine."Qty. per Unit of Measure";
                        AvailabilityDate := ServiceLine."Needed by Date";
                        Description := ServiceLine.Description;
                    end;
                end;
            Database::"Prod. Order Line":
                begin
                    if not Enum::"Production Order Status".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    Found := ProdOrderLine.Get(Enum::"Production Order Status".FromInteger(SourceSubtype), SourceNo, SourceProdOrderLine);
                    if Found then begin
                        SourceItemNo := ProdOrderLine."Item No.";
                        SourceLocationCode := ProdOrderLine."Location Code";
                        QtyPerUOM := ProdOrderLine."Qty. per Unit of Measure";
                        AvailabilityDate := ProdOrderLine."Due Date";
                        Description := ProdOrderLine.Description;
                    end;
                end;
            Database::"Prod. Order Component":
                begin
                    if not Enum::"Production Order Status".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    Found := ProdOrderComponent.Get(Enum::"Production Order Status".FromInteger(SourceSubtype), SourceNo, SourceProdOrderLine, SourceLineNo);
                    if Found then begin
                        SourceItemNo := ProdOrderComponent."Item No.";
                        SourceLocationCode := ProdOrderComponent."Location Code";
                        QtyPerUOM := ProdOrderComponent."Qty. per Unit of Measure";
                        AvailabilityDate := ProdOrderComponent."Due Date";
                        Description := ProdOrderComponent.Description;
                    end;
                end;
            Database::"Assembly Header":
                begin
                    if not Enum::"Assembly Document Type".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    Found := AssemblyHeader.Get(Enum::"Assembly Document Type".FromInteger(SourceSubtype), SourceNo);
                    if Found then begin
                        SourceItemNo := AssemblyHeader."Item No.";
                        SourceLocationCode := AssemblyHeader."Location Code";
                        QtyPerUOM := AssemblyHeader."Qty. per Unit of Measure";
                        AvailabilityDate := AssemblyHeader."Due Date";
                        Description := AssemblyHeader.Description;
                    end;
                end;
            Database::"Item Journal Line":
                begin
                    Found := ItemJournalLine.Get(CopyStr(SourceNo, 1, 10), SourceBatchName, SourceLineNo);
                    if Found then begin
                        // Business Central reserves only Transfer journal lines; the line decides, not the subtype that was sent.
                        if ItemJournalLine."Entry Type" <> ItemJournalLine."Entry Type"::Transfer then
                            exit(RespondNotTransferJournal(Argument, SourceSubtype, SourceNo, SourceBatchName, SourceLineNo));
                        if ItemJournalLine."Entry Type".AsInteger() <> SourceSubtype then
                            exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                        SourceItemNo := ItemJournalLine."Item No.";
                        SourceLocationCode := ItemJournalLine."Location Code";
                        QtyPerUOM := ItemJournalLine."Qty. per Unit of Measure";
                        AvailabilityDate := ItemJournalLine."Posting Date";
                        Description := ItemJournalLine.Description;
                    end;
                end;
            Database::"Sales Line":
                begin
                    if not Enum::"Sales Document Type".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    SalesLine.SetLoadFields(Type, "No.", "Location Code", "Qty. per Unit of Measure", "Shipment Date", Description, Reserve, "Drop Shipment", "Special Order", "Outstanding Quantity");
                    Found := SalesLine.Get(Enum::"Sales Document Type".FromInteger(SourceSubtype), SourceNo, SourceLineNo);
                    if Found then begin
                        if SalesLine.Type <> SalesLine.Type::Item then
                            exit(RespondNotItem(Argument, NotItemErr, SourceType, SourceNo, SourceLineNo));
                        if SalesLine."Outstanding Quantity" = 0 then begin
                            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ClosedLineErr, SourceNo, SourceLineNo), 'sourceLineNo', Format(SourceLineNo, 0, 9), SourceExpectedLbl, SourceNextStepLbl);
                            exit(false);
                        end;
                        if not ReservationPolicy.CheckSalesLinePolicy(Argument, SalesLine) then
                            exit(false);
                        SourceItemNo := SalesLine."No.";
                        SourceLocationCode := SalesLine."Location Code";
                        QtyPerUOM := SalesLine."Qty. per Unit of Measure";
                        AvailabilityDate := SalesLine."Shipment Date";
                        Description := SalesLine.Description;
                    end;
                end;
            Database::"Purchase Line":
                begin
                    if not Enum::"Purchase Document Type".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    PurchaseLine.SetLoadFields(Type, "No.", "Location Code", "Qty. per Unit of Measure", "Expected Receipt Date", Description);
                    Found := PurchaseLine.Get(Enum::"Purchase Document Type".FromInteger(SourceSubtype), SourceNo, SourceLineNo);
                    if Found then begin
                        if PurchaseLine.Type <> PurchaseLine.Type::Item then
                            exit(RespondNotItem(Argument, NotItemErr, SourceType, SourceNo, SourceLineNo));
                        SourceItemNo := PurchaseLine."No.";
                        SourceLocationCode := PurchaseLine."Location Code";
                        QtyPerUOM := PurchaseLine."Qty. per Unit of Measure";
                        AvailabilityDate := PurchaseLine."Expected Receipt Date";
                        Description := PurchaseLine.Description;
                    end;
                end;
            Database::"Transfer Line":
                begin
                    if not (SourceSubtype in [0, 1]) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    TransferLine.SetLoadFields("Item No.", "Transfer-from Code", "Transfer-to Code", "Qty. per Unit of Measure", "Shipment Date", "Receipt Date", Description);
                    Found := TransferLine.Get(SourceNo, SourceLineNo);
                    if Found then begin
                        SourceItemNo := TransferLine."Item No.";
                        QtyPerUOM := TransferLine."Qty. per Unit of Measure";
                        Description := TransferLine.Description;
                        if SourceSubtype = 1 then begin
                            SourceLocationCode := TransferLine."Transfer-to Code";
                            AvailabilityDate := TransferLine."Receipt Date";
                        end else begin
                            SourceLocationCode := TransferLine."Transfer-from Code";
                            AvailabilityDate := TransferLine."Shipment Date";
                        end;
                    end;
                end;
            Database::"Assembly Line":
                begin
                    if not Enum::"Assembly Document Type".Ordinals().Contains(SourceSubtype) then
                        exit(RespondSubtype(Argument, SubtypeErr, SourceSubtype, SourceType));
                    AssemblyLine.SetLoadFields(Type, "No.", "Location Code", "Qty. per Unit of Measure", "Due Date", Description);
                    Found := AssemblyLine.Get(Enum::"Assembly Document Type".FromInteger(SourceSubtype), SourceNo, SourceLineNo);
                    if Found then begin
                        if AssemblyLine.Type <> AssemblyLine.Type::Item then
                            exit(RespondNotItem(Argument, NotItemErr, SourceType, SourceNo, SourceLineNo));
                        SourceItemNo := AssemblyLine."No.";
                        SourceLocationCode := AssemblyLine."Location Code";
                        QtyPerUOM := AssemblyLine."Qty. per Unit of Measure";
                        AvailabilityDate := AssemblyLine."Due Date";
                        Description := AssemblyLine.Description;
                    end;
                end;
            Database::"Job Planning Line":
                begin
                    if not ReservationPolicy.ResolveProjectPlanningLine(Argument, SourceNo, SourceTaskNo, SourceLineNo, true, ProjectSubtype, ProjectContractEntryNo, SourceItemNo, SourceLocationCode, AvailabilityDate, QtyPerUOM, Description) then
                        exit(false);
                    Found := true;
                end;
            else begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(UnsupportedSourceErr, SourceType), 'sourceType', Format(SourceType, 0, 9), UnsupportedSourceExpectedTok, SourceNextStepLbl);
                exit(false);
            end;
        end;
        if not Found then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(SourceNotFoundErr, SourceType, SourceNo, SourceLineNo), 'sourceLineNo', Format(SourceLineNo, 0, 9), SourceExpectedLbl, SourceNextStepLbl);
            exit(false);
        end;
        if (ItemNo <> '') and (ItemNo <> SourceItemNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ItemMismatchErr, ItemNo, SourceItemNo), 'itemNo', ItemNo, SourceItemNo, SourceNextStepLbl);
            exit(false);
        end;
        if (LocationCode <> '') and (LocationCode <> SourceLocationCode) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(LocationMismatchErr, LocationCode, SourceLocationCode), 'locationCode', LocationCode, SourceLocationCode, SourceNextStepLbl);
            exit(false);
        end;
        ItemNo := SourceItemNo;
        LocationCode := SourceLocationCode;
        if QtyPerUOM = 0 then
            QtyPerUOM := 1;
        exit(true);
    end;

    local procedure RespondSubtype(var Argument: Record "Message Argument ori"; SubtypeErr: Text; SourceSubtype: Integer; SourceType: Integer): Boolean
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(SubtypeErr, SourceSubtype, SourceType), 'sourceSubtype', Format(SourceSubtype, 0, 9), SourceExpectedLbl, SourceNextStepLbl);
        exit(false);
    end;

    local procedure RespondNotTransferJournal(var Argument: Record "Message Argument ori"; SourceSubtype: Integer; TemplateName: Code[20]; BatchName: Code[10]; LineNo: Integer): Boolean
    var
        NotTransferErr: Label 'Item journal line %1 %2 %3 cannot be reserved. Only item journal lines with entry type Transfer (4) can be reserved.', Comment = '%1 = journal template name; %2 = journal batch name; %3 = line number; is-IS=Ekki er hægt að taka frá fyrir vörubókarlínu %1 %2 %3. Aðeins er hægt að taka frá fyrir vörubókarlínur með færslutegundinni Millifærsla (4).';
        NotTransferExpectedTok: Label 'an item journal line with entry type Transfer (4)', Comment = 'is-IS=vörubókarlína með færslutegundinni Millifærsla (4)';
        NotTransferNextStepTok: Label 'Name an item journal line with entry type Transfer and send sourceSubtype 4. This line cannot be reserved.', Comment = 'is-IS=Tilgreindu vörubókarlínu með færslutegundinni Millifærsla og sendu sourceSubtype 4. Ekki er hægt að taka frá fyrir þessa línu.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(NotTransferErr, TemplateName, BatchName, LineNo), 'sourceSubtype', Format(SourceSubtype, 0, 9), NotTransferExpectedTok, NotTransferNextStepTok);
        exit(false);
    end;

    local procedure RespondNotItem(var Argument: Record "Message Argument ori"; NotItemErr: Text; SourceType: Integer; SourceNo: Code[20]; SourceLineNo: Integer): Boolean
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(NotItemErr, SourceType, SourceNo, SourceLineNo), 'sourceLineNo', Format(SourceLineNo, 0, 9), SourceExpectedLbl, SourceNextStepLbl);
        exit(false);
    end;

    local procedure ReadInteger(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; KeyName: Text; Required: Boolean; var Value: Integer): Boolean
    var
        Token: JsonToken;
        Serialized: Text;
        Number: Decimal;
        MissingErr: Label '%1 is required.', Comment = '%1 = parameter name; is-IS=%1 er nauðsynlegt.';
        FormatErr: Label '%1 must be a whole number of 0 or more.', Comment = '%1 = parameter name; is-IS=%1 verður að vera heiltala, 0 eða stærri.';
        IntegerExpectedTok: Label 'a JSON integer', Comment = 'is-IS=JSON-heiltala';
    begin
        if not RequestJson.Get(KeyName, Token) then begin
            if Required then
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, KeyName), KeyName, '<missing>', IntegerExpectedTok, SourceNextStepLbl);
            exit(not Required);
        end;
        Token.WriteTo(Serialized);
        if not Token.IsValue() or Serialized.StartsWith('"') or not Evaluate(Number, Serialized, 9) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, KeyName), KeyName, Serialized, IntegerExpectedTok, SourceNextStepLbl);
            exit(false);
        end;
        if (Number <> Round(Number, 1)) or (Number < 0) or (Number > 2147483647) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, KeyName), KeyName, Serialized, IntegerExpectedTok, SourceNextStepLbl);
            exit(false);
        end;
        Value := Number;
        exit(true);
    end;

    local procedure ReadCode(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; KeyName: Text; Required: Boolean; MaxLength: Integer; var Value: Text): Boolean
    var
        Token: JsonToken;
        Serialized: Text;
        Raw: Text;
        MissingErr: Label '%1 is required.', Comment = '%1 = parameter name; is-IS=%1 er nauðsynlegt.';
        FormatErr: Label '%1 must be text of at most %2 characters.', Comment = '%1 = parameter name; %2 = maximum length; is-IS=%1 verður að vera texti að hámarki %2 stafir.';
        StringExpectedTok: Label 'a JSON string', Comment = 'is-IS=JSON-strengur';
    begin
        if not RequestJson.Get(KeyName, Token) then begin
            if Required then
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, KeyName), KeyName, '<missing>', StringExpectedTok, SourceNextStepLbl);
            exit(not Required);
        end;
        Token.WriteTo(Serialized);
        if not Token.IsValue() or not Serialized.StartsWith('"') then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, KeyName, MaxLength), KeyName, Serialized, StringExpectedTok, SourceNextStepLbl);
            exit(false);
        end;
        Raw := Token.AsValue().AsText();
        if (StrLen(Raw) > MaxLength) or (Required and (Raw = '')) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, KeyName, MaxLength), KeyName, Raw, StringExpectedTok, SourceNextStepLbl);
            exit(false);
        end;
        Value := UpperCase(Raw);
        exit(true);
    end;
}
