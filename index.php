<?php

declare(strict_types=1);

require __DIR__ . '/vendor/autoload.php';

use Acme\Payments\PaymentService;

$service = new PaymentService();
echo 'Transaction: ' . $service->charge(42.50, 'USD') . PHP_EOL;
