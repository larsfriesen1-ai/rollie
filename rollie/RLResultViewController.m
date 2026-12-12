//
//  RLResultViewController.m
//

#import "RLResultViewController.h"
#import "RLDownloadManager.h"
#import "RLHistoryStore.h"
#import "RLTheme.h"

@interface RLHistoryViewController : UITableViewController
@end

static UIColor *RLGroupBackground(void) {
	return RLColorRGBA(239.0f, 239.0f, 244.0f, 1.0f);
}

#pragma mark - Payload cell

@interface RLPayloadCell : UITableViewCell
@property (nonatomic, strong) UILabel *kindLabel;
@property (nonatomic, strong) UILabel *payloadLabel;
- (void)configureWithLink:(RLLink *)link;
@end

@implementation RLPayloadCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
	self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
	if (self) {
		self.selectionStyle = UITableViewCellSelectionStyleNone;

		_kindLabel = [[UILabel alloc] initWithFrame:CGRectZero];
		_kindLabel.font = RLFontMedium(11.0f);
		_kindLabel.textColor = [UIColor colorWithWhite:0.45f alpha:1.0f];
		_kindLabel.backgroundColor = [UIColor clearColor];
		[self.contentView addSubview:_kindLabel];

		_payloadLabel = [[UILabel alloc] initWithFrame:CGRectZero];
		_payloadLabel.font = [UIFont fontWithName:@"Courier" size:13.0f] ?: [UIFont systemFontOfSize:13.0f];
		_payloadLabel.textColor = [UIColor colorWithWhite:0.08f alpha:1.0f];
		_payloadLabel.numberOfLines = 0;
		_payloadLabel.backgroundColor = [UIColor clearColor];
		[self.contentView addSubview:_payloadLabel];
	}
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat width = self.contentView.bounds.size.width;
	_kindLabel.frame = CGRectMake(16.0f, 10.0f, width - 32.0f, 14.0f);
	CGFloat payloadHeight = self.contentView.bounds.size.height - 30.0f;
	_payloadLabel.frame = CGRectMake(16.0f, 26.0f, width - 32.0f, MAX(18.0f, payloadHeight));
}

- (void)configureWithLink:(RLLink *)link {
	self.kindLabel.text = [link.kindTitle uppercaseString];
	self.payloadLabel.text = [link.payload length] ? link.payload : @"(empty)";

	if (link.kind == RLLinkKindWiFi) {
		NSMutableString *text = [NSMutableString string];
		[text appendFormat:@"network  %@\n", link.wifiSSID ?: @""];
		[text appendFormat:@"security %@\n", link.wifiSecurity ?: @""];
		[text appendFormat:@"password %@", [link.wifiPassword length] ? link.wifiPassword : @"(none)"];
		self.payloadLabel.text = text;
	}
}

@end

#pragma mark - Result view controller

@interface RLResultViewController () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation RLResultViewController {
	RLLink *_link;
	UITableView *_tableView;
	NSArray *_actions;
}

- (instancetype)initWithLink:(RLLink *)link {
	self = [super initWithNibName:nil bundle:nil];
	if (self) {
		_link = link;
		_actions = link.actions ? link.actions : @[];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];

	self.title = @"Rollie";
	self.view.backgroundColor = RLGroupBackground();

	_tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
	_tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_tableView.dataSource = self;
	_tableView.delegate = self;
	_tableView.backgroundColor = RLGroupBackground();
	_tableView.separatorColor = [UIColor colorWithWhite:0.78f alpha:1.0f];
	[self.view addSubview:_tableView];

	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
																						   target:self
																						   action:@selector(doneTapped)];
	self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"History"
																			 style:UIBarButtonItemStylePlain
																			target:self
																			action:@selector(historyTapped)];
	self.navigationController.navigationBar.tintColor = RLSystemBlue();
}

- (void)doneTapped {
	[self dismissViewControllerAnimated:YES completion:^{
		if (self.onFinish) {
			self.onFinish();
		}
	}];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	if (section == 0) {
		return 1;
	}
	if (section == 1) {
		return (NSInteger)[_actions count];
	}
	return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	if (section == 1) {
		return @"Actions";
	}
	if (section == 2) {
		return @"Details";
	}
	return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == 0) {
		NSString *payload = _link.kind == RLLinkKindWiFi ? [NSString stringWithFormat:@"%@\n%@\n%@",
														   _link.wifiSSID ?: @"", _link.wifiSecurity ?: @"", _link.wifiPassword ?: @""] : _link.payload;
		CGRect rect = [payload boundingRectWithSize:CGSizeMake(tableView.bounds.size.width - 64.0f, CGFLOAT_MAX)
										   options:NSStringDrawingUsesLineFragmentOrigin
										attributes:@{NSFontAttributeName: ([UIFont fontWithName:@"Courier" size:13.0f] ?: [UIFont systemFontOfSize:13.0f])}
										   context:nil];
		return MAX(58.0f, ceilf((float)rect.size.height) + 40.0f);
	}
	return 44.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == 0) {
		static NSString *payloadIdentifier = @"RLPayloadCell";
		RLPayloadCell *cell = (RLPayloadCell *)[tableView dequeueReusableCellWithIdentifier:payloadIdentifier];
		if (!cell) {
			cell = [[RLPayloadCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:payloadIdentifier];
		}
		[cell configureWithLink:_link];
		return cell;
	}

	static NSString *identifier = @"RLActionCell";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
		cell.textLabel.font = RLFontRegular(16.0f);
		cell.textLabel.textColor = [UIColor colorWithWhite:0.05f alpha:1.0f];
		cell.accessoryType = UITableViewCellAccessoryNone;
	}
	cell.imageView.image = nil;

	if (indexPath.section == 1) {
		RLAction *action = [_actions objectAtIndex:(NSUInteger)indexPath.row];
		cell.textLabel.text = action.title;
		cell.textLabel.textColor = RLSystemBlue();
		UIImage *glyph = RLGlyph(action.glyph, CGSizeMake(19.0f, 19.0f), RLSystemBlue());
		cell.imageView.image = glyph;
	} else {
		cell.textLabel.textColor = [UIColor colorWithWhite:0.35f alpha:1.0f];
		cell.textLabel.font = RLFontRegular(14.0f);
		if (indexPath.row == 0) {
			cell.textLabel.text = _link.kindTitle ? _link.kindTitle : @"Unknown";
		} else if (indexPath.row == 1) {
			cell.textLabel.text = [NSString stringWithFormat:@"Scheme: %@", [_link schemeDescription]];
		} else {
			cell.textLabel.text = [NSString stringWithFormat:@"Length: %lu characters", (unsigned long)[_link.payload length]];
		}
	}
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if (indexPath.section != 1) {
		return;
	}
	RLAction *action = [_actions objectAtIndex:(NSUInteger)indexPath.row];
	[self performAction:action];
}

#pragma mark - Actions

- (void)performAction:(RLAction *)action {
	NSString *identifier = action.identifier;
	NSString *payload = _link.payload;

	if ([identifier isEqualToString:RLActionOpen]) {
		[self openString:_link.openURLString ? _link.openURLString : payload];
		return;
	}
	if ([identifier isEqualToString:RLActionCopy] || [identifier isEqualToString:RLActionOTP]) {
		[UIPasteboard generalPasteboard].string = payload;
		RLToast(@"Copied");
		return;
	}
	if ([identifier isEqualToString:RLActionWiFi]) {
		NSString *password = _link.wifiPassword;
		if ([password length]) {
			[UIPasteboard generalPasteboard].string = password;
			RLToast(@"Password copied");
		} else {
			[UIPasteboard generalPasteboard].string = payload;
			RLToast(@"Open network \u00b7 no password");
		}
		return;
	}
	if ([identifier isEqualToString:RLActionContact]) {
		[UIPasteboard generalPasteboard].string = payload;
		RLToast(@"Contact card copied");
		return;
	}
	if ([identifier isEqualToString:RLActionShare]) {
		[self sharePayload];
		return;
	}
	if ([identifier isEqualToString:RLActionDownload]) {
		NSString *target = _link.openURLString ? _link.openURLString : payload;
		[[RLDownloadManager sharedManager] downloadURLString:target suggestedName:_link.fileName];
		return;
	}
	if ([identifier isEqualToString:RLActionSavePhotos]) {
		[[RLDownloadManager sharedManager] downloadImageAndSave:(_link.openURLString ? _link.openURLString : payload)];
		return;
	}
	if ([identifier isEqualToString:RLActionSearch]) {
		NSString *query = [payload stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
		[self openString:[NSString stringWithFormat:@"https://www.google.com/search?q=%@", query]];
		return;
	}
	if ([identifier isEqualToString:RLActionCall]) {
		[self openString:[NSString stringWithFormat:@"tel://%@", [payload stringByReplacingOccurrencesOfString:@"tel:" withString:@""]]];
		return;
	}
	if ([identifier isEqualToString:RLActionMessage]) {
		[self openString:payload];
		return;
	}
	if ([identifier isEqualToString:RLActionMail]) {
		[self openString:_link.openURLString ? _link.openURLString : payload];
		return;
	}
	if ([identifier isEqualToString:RLActionMaps]) {
		[self openString:_link.openURLString ? _link.openURLString : payload];
		return;
	}
}

- (void)openString:(NSString *)string {
	NSURL *url = [NSURL URLWithString:string];
	if (!url) {
		url = [NSURL URLWithString:[string stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding]];
	}
	if (!url) {
		RLToast(@"That link can't be opened");
		return;
	}
	UIApplication *application = [UIApplication sharedApplication];
	if ([application canOpenURL:url]) {
		[application openURL:url];
	} else {
		RLToast(@"No app can open that link");
	}
}

- (void)sharePayload {
	NSString *payload = _link.payload;
	UIActivityViewController *controller = [[UIActivityViewController alloc] initWithActivityItems:@[payload ? payload : @""]
																			 applicationActivities:nil];
	[self presentViewController:controller animated:YES completion:nil];
}

#pragma mark - History

- (void)historyTapped {
	RLHistoryViewController *history = [[RLHistoryViewController alloc] initWithStyle:UITableViewStyleGrouped];
	history.title = @"History";
	[self.navigationController pushViewController:history animated:YES];
}

@end

#pragma mark - History view controller

@implementation RLHistoryViewController {
	NSArray *_entries;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.tableView.backgroundColor = RLGroupBackground();
	[self reload];
}

- (void)reload {
	_entries = [[RLHistoryStore sharedStore] entries];
	[self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return (NSInteger)[_entries count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return [_entries count] ? @"Scanned Codes" : nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return [_entries count] ? nil : @"Nothing scanned yet. Point Rollie at a code.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	static NSString *identifier = @"RLHistoryCell";
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
		cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
		cell.textLabel.font = RLFontRegular(15.0f);
		cell.detailTextLabel.font = RLFontRegular(11.0f);
		cell.detailTextLabel.textColor = [UIColor grayColor];
	}
	RLHistoryEntry *entry = [_entries objectAtIndex:(NSUInteger)indexPath.row];
	cell.textLabel.text = RLShortenText(entry.payload, 42);

	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	formatter.dateStyle = NSDateFormatterShortStyle;
	formatter.timeStyle = NSDateFormatterShortStyle;
	NSString *kind = [entry.kindTitle length] ? entry.kindTitle : @"Code";
	cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ \u00b7 %@", kind, [formatter stringFromDate:entry.date]];
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	RLHistoryEntry *entry = [_entries objectAtIndex:(NSUInteger)indexPath.row];
	RLLink *link = [RLLink linkWithPayload:entry.payload];
	RLResultViewController *controller = [[RLResultViewController alloc] initWithLink:link];
	[self.navigationController pushViewController:controller animated:YES];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	if ([self.navigationController.viewControllers count] > 1) {
		UIBarButtonItem *clear = [[UIBarButtonItem alloc] initWithTitle:@"Clear"
																 style:UIBarButtonItemStylePlain
																target:self
																action:@selector(clearTapped)];
		self.navigationItem.rightBarButtonItem = clear;
	}
	[self reload];
}

- (void)clearTapped {
	[[RLHistoryStore sharedStore] clear];
	[self reload];
}

@end
